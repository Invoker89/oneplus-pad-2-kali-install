#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Port the working 7.4 Caihong camera stack into pad2-linux (7.3) at CI build time.

Downloads GPL driver sources from Osilvfe/linux@13eb708 (the exact 7.4 tree of the
working Osilvfe camera kernel), verifies SHA-256 of every file, adapts the 7.4-only
V4L2/devm APIs to 7.3, enables CCI SCL stretching for the camera sensors and updates
the caihong DT endpoints (clock-lanes/data-lanes/link-frequencies, no dma-coherent on ISP).

Usage: python3 scripts/patch-camera-73.py KERNEL_SOURCE_DIR [--cache-dir DIR]

Only GPL kernel driver sources are fetched (no proprietary firmware/blobs).
"""
import argparse

import glob
import hashlib
import json
import os
import re
import sys
import tempfile
import urllib.request


def _read(p):
    with open(p, 'r', encoding='utf-8', errors='surrogateescape') as f:
        return f.read()


def _write(p, s):
    with open(p, 'w', encoding='utf-8', errors='surrogateescape') as f:
        f.write(s)


def transform_drivers(root):
    files = []
    files += glob.glob(root + '/drivers/media/platform/qcom/camss/*.c')
    files += glob.glob(root + '/drivers/media/platform/qcom/camss/*.h')
    files += glob.glob(root + '/drivers/media/platform/qcom/camera-icp/*.c')
    files += glob.glob(root + '/drivers/media/platform/qcom/camera-icp/*.h')
    files += [root + '/drivers/remoteproc/qcom_camera_icp_main.c']
    files += [root + '/drivers/remoteproc/qcom_camera_icp_hfi.c']
    files += [root + '/drivers/media/i2c/' + x for x in ('sc1320cs.c', 'sc820cs.c', 'gt9772.c')]

    for p in files:
        if not os.path.exists(p):
            continue
        orig = s = _read(p)
        # 7.4 v4l2_subdev_client_info removed in 7.3 API
        s = re.sub(r'^[ \t]*const struct v4l2_subdev_client_info \*ci,[ \t]*\n', '', s, flags=re.M)
        s = s.replace(', ci,', ',')
        # v4l2_subdev set_format(sd, cfg/fh, format) -> 7.3 (sd, format) without NULL state slot
        s = re.sub(r'(\w+_set_format\(sd), NULL, (fh \? [^)]+)\)', r'\1, \2)', s)
        # 7.4 typed devm allocations -> generic devm_k* (also with NULL =, or simple forms)
        s = re.sub(r'devm_kzalloc_objs\(\s*([^,()]+)\s*,\s*\*\s*([^,]+?)\s*,\s*([^()]+(?:\([^()]*\))?[^()]*?)\s*\)',
                   r'devm_kcalloc(\1, \3, sizeof(*\2), GFP_KERNEL)', s)
        s = re.sub(r'devm_kzalloc_obj\(\s*([^,()]+)\s*,\s*\*\s*([^)]+?)\s*\)',
                   r'devm_kzalloc(\1, sizeof(*\2), GFP_KERNEL)', s)
        s = re.sub(r'devm_kmalloc_obj\(\s*([^,()]+)\s*,\s*\*\s*([^)]+?)\s*\)',
                   r'devm_kmalloc(\1, sizeof(*\2), GFP_KERNEL)', s)
        if s != orig:
            _write(p, s)

    # camss Kconfig: drop PHY_QCOM_MIPI_CSI2 imply (absent in 7.3), select GENERIC_PHY_MIPI_DPHY
    kc = root + '/drivers/media/platform/qcom/camss/Kconfig'
    s = _read(kc)
    s = s.replace('\timply PHY_QCOM_MIPI_CSI2\n', '')
    if 'GENERIC_PHY_MIPI_DPHY' not in s and 'select GENERIC_PHY\n' in s:
        s = s.replace('\tselect GENERIC_PHY\n', '\tselect GENERIC_PHY\n\tselect GENERIC_PHY_MIPI_DPHY\n', 1)
    _write(kc, s)

    # property.h scoped iterator (7.4 macro)
    p = root + '/include/linux/property.h'
    s = _read(p)
    anchor = ('#define fwnode_graph_for_each_endpoint(fwnode, child)\t\t\t\t\\\n'
              '\tfor (child = fwnode_graph_get_next_endpoint(fwnode, NULL); child;\t\\\n'
              '\t     child = fwnode_graph_get_next_endpoint(fwnode, child))\n')
    if 'fwnode_graph_for_each_endpoint_scoped' not in s:
        assert anchor in s, 'property.h anchor missing'
        add = ('\n#define fwnode_graph_for_each_endpoint_scoped(fwnode, child)\t\t\t\\\n'
               '\tfor (struct fwnode_handle *child __free(fwnode_handle) =\t\t\\\n'
               '\t\tfwnode_graph_get_next_endpoint(fwnode, NULL);\t\t\t\\\n'
               '\t     child; child = fwnode_graph_get_next_endpoint(fwnode, child))\n')
        s = s.replace(anchor, anchor + add, 1)
        _write(p, s)

    # phy.h prototypes + stubs
    p = root + '/include/linux/phy/phy.h'
    s = _read(p)
    if 'phy_get_by_of_node' not in s:
        a = ('struct phy *devm_of_phy_get_by_index(struct device *dev, struct device_node *np,\n'
             '\t\t\t\t     int index);\n')
        assert a in s, 'phy.h proto anchor missing'
        s = s.replace(a, a + 'struct phy *phy_get_by_of_node(struct device_node *np);\n'
                            'struct phy *devm_phy_get_by_of_node(struct device *dev, struct device_node *np);\n', 1)
        b = ('static inline struct phy *devm_of_phy_get_by_index(struct device *dev,\n'
             '\t\t\t\t\t\t   struct device_node *np,\n'
             '\t\t\t\t\t\t   int index)\n{\n\treturn ERR_PTR(-ENOSYS);\n}\n')
        assert b in s, 'phy.h stub anchor missing'
        s = s.replace(b, b + ('\nstatic inline struct phy *phy_get_by_of_node(struct device_node *np)\n{\n'
                            '\treturn ERR_PTR(-ENOSYS);\n}\n\n'
                            'static inline struct phy *devm_phy_get_by_of_node(struct device *dev,\n'
                            '\t\t\t\t\t\t  struct device_node *np)\n{\n\treturn ERR_PTR(-ENOSYS);\n}\n'), 1)
        _write(p, s)

    # phy-core.c implementations
    p = root + '/drivers/phy/phy-core.c'
    s = _read(p)
    if 'phy_get_by_of_node(struct device_node' not in s:
        a = 'EXPORT_SYMBOL_GPL(of_phy_get);\n'
        assert a in s, 'phy-core anchor missing'
        impl = (
            '\nstatic struct phy *_of_phy_get_by_node(struct device_node *np)\n{\n'
            '\tstruct of_phandle_args args = { .np = np, .args_count = 0 };\n'
            '\tstruct phy_provider *phy_provider;\n'
            '\tstruct phy *phy;\n\n'
            '\tmutex_lock(&phy_provider_mutex);\n'
            '\tphy_provider = of_phy_provider_lookup(args.np);\n'
            '\tif (IS_ERR(phy_provider) || !try_module_get(phy_provider->owner)) {\n'
            '\t\tphy = ERR_PTR(-EPROBE_DEFER);\n'
            '\t\tgoto out_unlock;\n\t}\n\n'
            '\tif (!of_device_is_available(args.np)) {\n'
            '\t\tdev_warn(phy_provider->dev, "Requested PHY is disabled\\n");\n'
            '\t\tphy = ERR_PTR(-ENODEV);\n'
            '\t\tgoto out_put_module;\n\t}\n\n'
            '\tphy = phy_provider->of_xlate(phy_provider->dev, &args);\n\n'
            'out_put_module:\n\tmodule_put(phy_provider->owner);\n'
            'out_unlock:\n\tmutex_unlock(&phy_provider_mutex);\n'
            '\treturn phy;\n}\n\n'
            'struct phy *phy_get_by_of_node(struct device_node *np)\n{\n'
            '\tstruct phy *phy;\n\n'
            '\tphy = _of_phy_get_by_node(np);\n'
            '\tif (IS_ERR(phy))\n\t\treturn phy;\n\n'
            '\tif (!try_module_get(phy->ops->owner))\n'
            '\t\treturn ERR_PTR(-EPROBE_DEFER);\n\n'
            '\tget_device(&phy->dev);\n\n'
            '\treturn phy;\n}\nEXPORT_SYMBOL_GPL(phy_get_by_of_node);\n\n'
            'struct phy *devm_phy_get_by_of_node(struct device *dev, struct device_node *np)\n{\n'
            '\tstruct phy **ptr, *phy;\n'
            '\tstruct device_link *link;\n\n'
            '\tptr = devres_alloc(devm_phy_release, sizeof(*ptr), GFP_KERNEL);\n'
            '\tif (!ptr)\n\t\treturn ERR_PTR(-ENOMEM);\n\n'
            '\tphy = phy_get_by_of_node(np);\n'
            '\tif (IS_ERR(phy)) {\n\t\tdevres_free(ptr);\n\t\treturn phy;\n\t}\n\n'
            '\t*ptr = phy;\n\tdevres_add(dev, ptr);\n'
            '\tlink = device_link_add(dev, &phy->dev, DL_FLAG_STATELESS);\n'
            '\tif (!link)\n\t\tdev_dbg(dev, "failed to create device link to %s\\n",\n'
            '\t\t\tdev_name(phy->dev.parent));\n\n'
            '\treturn phy;\n}\nEXPORT_SYMBOL_GPL(devm_phy_get_by_of_node);\n'
        )
        s = s.replace(a, a + impl, 1)
        _write(p, s)

    # CCI SCL stretch enable for camera sensors
    p = root + '/drivers/i2c/busses/i2c-qcom-cci.c'
    if os.path.exists(p):
        s = _read(p)
        s = s.replace('.scl_stretch_en = 0,', '.scl_stretch_en = 1,')
        _write(p, s)

    # caihong DTS: endpoints + remove dma-coherent on camss
    p = root + '/arch/arm64/boot/dts/qcom/sm8650-oneplus-caihong.dts'
    s = _read(p)
    s = s.replace('''data-lanes = <1 2 3 4>;
\t\t\t\tlink-frequencies = /bits/ 64 <366000000>;''',
                  '''clock-lanes = <7>;
\t\t\t\tdata-lanes = <0 1 2 3>;
\t\t\t\tlink-frequencies = /bits/ 64 <457500000>;''')
    s = s.replace('''data-lanes = <1 2 3 4>;
\t\t\t\tlink-frequencies = /bits/ 64 <600000000>;''',
                  '''clock-lanes = <7>;
\t\t\t\tdata-lanes = <0 1 2 3>;
\t\t\t\tlink-frequencies = /bits/ 64 <750000000>;''')
    s = re.sub(r'(&camss\s*\{[^{}]*?)\n\t\tdma-coherent;', r'\1', s)
    _write(p, s)


OSILVFE_REV = '13eb708bbb65a43afa096bea161492a02120199e'

CAMSS_FILES = [
    "drivers/media/platform/qcom/camss/Kconfig",
    "drivers/media/platform/qcom/camss/Makefile",
    "drivers/media/platform/qcom/camss/camss-csid-340.c",
    "drivers/media/platform/qcom/camss/camss-csid-4-1.c",
    "drivers/media/platform/qcom/camss/camss-csid-4-7.c",
    "drivers/media/platform/qcom/camss/camss-csid-680.c",
    "drivers/media/platform/qcom/camss/camss-csid-gen1.h",
    "drivers/media/platform/qcom/camss/camss-csid-gen2.c",
    "drivers/media/platform/qcom/camss/camss-csid-gen2.h",
    "drivers/media/platform/qcom/camss/camss-csid-gen3.c",
    "drivers/media/platform/qcom/camss/camss-csid-gen3.h",
    "drivers/media/platform/qcom/camss/camss-csid.c",
    "drivers/media/platform/qcom/camss/camss-csid.h",
    "drivers/media/platform/qcom/camss/camss-csiphy-2ph-1-0.c",
    "drivers/media/platform/qcom/camss/camss-csiphy-3ph-1-0.c",
    "drivers/media/platform/qcom/camss/camss-csiphy.c",
    "drivers/media/platform/qcom/camss/camss-csiphy.h",
    "drivers/media/platform/qcom/camss/camss-format.c",
    "drivers/media/platform/qcom/camss/camss-format.h",
    "drivers/media/platform/qcom/camss/camss-ispif.c",
    "drivers/media/platform/qcom/camss/camss-ispif.h",
    "drivers/media/platform/qcom/camss/camss-tpg-gen1.c",
    "drivers/media/platform/qcom/camss/camss-tpg.c",
    "drivers/media/platform/qcom/camss/camss-tpg.h",
    "drivers/media/platform/qcom/camss/camss-vfe-17x.c",
    "drivers/media/platform/qcom/camss/camss-vfe-340.c",
    "drivers/media/platform/qcom/camss/camss-vfe-4-1.c",
    "drivers/media/platform/qcom/camss/camss-vfe-4-7.c",
    "drivers/media/platform/qcom/camss/camss-vfe-4-8.c",
    "drivers/media/platform/qcom/camss/camss-vfe-480.c",
    "drivers/media/platform/qcom/camss/camss-vfe-680.c",
    "drivers/media/platform/qcom/camss/camss-vfe-gen1.c",
    "drivers/media/platform/qcom/camss/camss-vfe-gen1.h",
    "drivers/media/platform/qcom/camss/camss-vfe-gen3.c",
    "drivers/media/platform/qcom/camss/camss-vfe-vbif.c",
    "drivers/media/platform/qcom/camss/camss-vfe-vbif.h",
    "drivers/media/platform/qcom/camss/camss-vfe.c",
    "drivers/media/platform/qcom/camss/camss-vfe.h",
    "drivers/media/platform/qcom/camss/camss-video.c",
    "drivers/media/platform/qcom/camss/camss-video.h",
    "drivers/media/platform/qcom/camss/camss.c",
    "drivers/media/platform/qcom/camss/camss.h"
]

FILES_SHA256 = {
    "drivers/media/i2c/gt9772.c": "963a6fa25304023a68a99587a61d0ecd9e12cc4cbead08a6d4e795d5e868f845",
    "drivers/media/i2c/sc1320cs-caihong-regs.h": "debce1f4b14c2d1cf9f06322723d7ea4484409806dc6bc4cfa20a85e31ab5d99",
    "drivers/media/i2c/sc1320cs.c": "fd5bd533b6a28d3a221562be49896c7ca2cf3134b78f8305b91e4ac0ebf87430",
    "drivers/media/i2c/sc820cs-caihong-regs.h": "837c19f88431715f4ee6a4a533dbc1f32734a1a2ac7d80d5dc2e9baea70e66c9",
    "drivers/media/i2c/sc820cs.c": "73e3befbbe4158e855d9216163d706ff8220400632e852450a18bb3cb2334926",
    "drivers/media/platform/qcom/camera-icp/Kconfig": "69d4921bc53d84081f6993457b932f093d7c26944c1b8436dfde387bd70fc684",
    "drivers/media/platform/qcom/camera-icp/Makefile": "aa1f3157453ab1fd7e02100593a7989eae0f839b667f095925b617d44c8ae474",
    "drivers/media/platform/qcom/camera-icp/qcom-camera-icp-bps.c": "7ccd809a7407dc6617a8770cd3045beea96056616a1f282704738a895e70e7e6",
    "drivers/media/platform/qcom/camera-icp/qcom-camera-native.c": "83ce3db512aa11bfa1f8cba050ed26a62dd5f5c8af4fbf37a7a098b560aa70c3",
    "drivers/media/platform/qcom/camss/Kconfig": "9ada3233af92e929abb81722cb17434ff70aa686354bf2b1f39cf8e89ff7dcf0",
    "drivers/media/platform/qcom/camss/Makefile": "d9167adce8503ccc29854d4d76cb633957fe7b5794146d48bdd687742072e79e",
    "drivers/media/platform/qcom/camss/camss-csid-340.c": "75c352a85330a813fb02271e0f52208b380b8e6b002fcdfd7a291ac191848658",
    "drivers/media/platform/qcom/camss/camss-csid-4-1.c": "12e2907fbc8aa5e09670e2169ac93cd103795d07dfad9be3c00598ad91420f64",
    "drivers/media/platform/qcom/camss/camss-csid-4-7.c": "de87454462a015d7a01a2d29f63da4793f5953d62c2038f446b66e7149c31973",
    "drivers/media/platform/qcom/camss/camss-csid-680.c": "a2253e47c3f5bd0d3f113b18e8fa50a8212796869ee6fee4ce70e15cfa7d18a3",
    "drivers/media/platform/qcom/camss/camss-csid-gen1.h": "973bb1c556229fa190dcdb9e77cdc98fae3b964df3bb97af650fc0c0c4392d7f",
    "drivers/media/platform/qcom/camss/camss-csid-gen2.c": "b12324980ee9759e34f6591f3dc6669c1dd70ec16859e50d177929953e60b3c0",
    "drivers/media/platform/qcom/camss/camss-csid-gen2.h": "aa06ec13ac34c76ee71f646dea5b3e7fc98d6d3fc6e19b137eacb1ee37ad6a49",
    "drivers/media/platform/qcom/camss/camss-csid-gen3.c": "72fc226c26b4a086ecb06def9862b31043dabb0f951629ed640cf4479383b16b",
    "drivers/media/platform/qcom/camss/camss-csid-gen3.h": "059c9bdf11de22f39f3abeff2bf780eb66eb0d553fb7f9dc6f2ca55a74ee5e57",
    "drivers/media/platform/qcom/camss/camss-csid.c": "740e54c6b09e01a59f739298b7d9aa4fdbead5c23f9c63116c212fd5b27ce024",
    "drivers/media/platform/qcom/camss/camss-csid.h": "1326f2585047f933c26af38021733a64068eefa8f79e7d08e1295ec900e3ac9c",
    "drivers/media/platform/qcom/camss/camss-csiphy-2ph-1-0.c": "370181d484c6284820e867089b72ec4e2e7d21becce512cbf0902db9f1e8080f",
    "drivers/media/platform/qcom/camss/camss-csiphy-3ph-1-0.c": "a49876e8fabcfa173fdd8de68fc1e2d1d73dad7e8544e93ad843c3758086bb5c",
    "drivers/media/platform/qcom/camss/camss-csiphy.c": "5b707e412404f2c0cc6075fe3d05ce1fd9e4706dbe6d68e64c9348dccd313be6",
    "drivers/media/platform/qcom/camss/camss-csiphy.h": "1e88d857aef2f0b804705ebc117af849ecdf53eef910ba1aa02a1daed51f330b",
    "drivers/media/platform/qcom/camss/camss-format.c": "6241fd017d136af2d2a8483c7811d1338e8a5ede65b499a953efc0885c43f53d",
    "drivers/media/platform/qcom/camss/camss-format.h": "6c777565a3cf5e90a6380dc2ab11753759c509ac2fb2a2b8c6e3a4de679d2b36",
    "drivers/media/platform/qcom/camss/camss-ispif.c": "26be00bfa86977255d0c42bc35cc55397f8ede4e18c764da814da5359a5e6bcf",
    "drivers/media/platform/qcom/camss/camss-ispif.h": "36045eece5c4b3e98a35a68fcfed569d588b52a0b80bd80439245ba6e1906842",
    "drivers/media/platform/qcom/camss/camss-tpg-gen1.c": "7def09f8c4f44720b72a19fa98ee92b611dc66f0e0dab365d4b95a5e3cf8faef",
    "drivers/media/platform/qcom/camss/camss-tpg.c": "2a654b191c36cfb0c05812c0d5b4bae0ca29d4b34c19f3c686dfaf3c15a62e9b",
    "drivers/media/platform/qcom/camss/camss-tpg.h": "4a9b6e4e2b859661134d462a02556c9573c756e1c9bc88ef9656e528950671ab",
    "drivers/media/platform/qcom/camss/camss-vfe-17x.c": "2d2be5778b778236de57b835c45e4db6e54f56bff419f6da7546c7927642b642",
    "drivers/media/platform/qcom/camss/camss-vfe-340.c": "e2668fe9d8e590cc5922d92a01cb1001ac79477c9f31330c4580639350150170",
    "drivers/media/platform/qcom/camss/camss-vfe-4-1.c": "b2aa4150cddedd87c6be180a70d44d9a86eba75a8022f36533537c0d0aa47be7",
    "drivers/media/platform/qcom/camss/camss-vfe-4-7.c": "50f4f0eecbab9b9b1359bd35bcf574ce5ece9b0e5d01103d924681cfaa7b3e58",
    "drivers/media/platform/qcom/camss/camss-vfe-4-8.c": "d95684c0f18b53ec0d7385fd0a62d5757db1d02cd7bcddcf9ee7e9b8ef7b1eb1",
    "drivers/media/platform/qcom/camss/camss-vfe-480.c": "923f8e6bf779e62555ce24f46ae40b35417dc86b147dcc7d3b326528e6111a4d",
    "drivers/media/platform/qcom/camss/camss-vfe-680.c": "c5e1b8b57c0aca5cf2d0d92bbd47cf9513f4aac70bb3385f4c7c2e7d8c414375",
    "drivers/media/platform/qcom/camss/camss-vfe-gen1.c": "4ea6d35ea13ef50cc25b5bdc00ecb92361bc8b69da5828186989368d442f22ba",
    "drivers/media/platform/qcom/camss/camss-vfe-gen1.h": "ca014d421ab7d93ceb01005d415953c65bc483f9991937d9a5681a92cc3cb8a8",
    "drivers/media/platform/qcom/camss/camss-vfe-gen3.c": "8944ab518964bba7d705f8fe057c3e4a04cd75bf832ed3b7926d3f6343e76255",
    "drivers/media/platform/qcom/camss/camss-vfe-vbif.c": "f11e75cb2e52d9afa6ee374d6dda30d50857a0daea68aab3926943318d7aada8",
    "drivers/media/platform/qcom/camss/camss-vfe-vbif.h": "69642214067893253c6da1e32c7ad11f83f66b3d48158bbc34fa86d96d969cb6",
    "drivers/media/platform/qcom/camss/camss-vfe.c": "a736786adf7327abb2234feea2a61231be4683302848ee0489cb8dd58c7ae7b4",
    "drivers/media/platform/qcom/camss/camss-vfe.h": "6879bfd289381821ab1a0cfe21b94eb014b7a4d96e6c7930531a839a298019f7",
    "drivers/media/platform/qcom/camss/camss-video.c": "1ca3fbb7c457ac899b3e33c2adacfb185820312a1a42d084a68ab902bd8a4004",
    "drivers/media/platform/qcom/camss/camss-video.h": "0a65d1ddefff873d84df27047442faa73835e106b57b7787fe41a6cd503dba0b",
    "drivers/media/platform/qcom/camss/camss.c": "27ab33689a4c9cdeaec9e0a9295d80fc142e7741fa314d3d845f87cd323277dd",
    "drivers/media/platform/qcom/camss/camss.h": "fa138856b079ecaf1ed4a6c63de2a1a578d5c8062adaac666de57383ac09d9a7",
    "drivers/remoteproc/qcom_camera_icp_bps.h": "2c4785acb7ad55ffa00354c725308eb7a4b0e38419fa7525212768fa3dafe7d2",
    "drivers/remoteproc/qcom_camera_icp_main.c": "cddcc864930b7e72aeda465c780cc419bc2c94e43e55f1b58d6f695fcf1757f3",
    "include/linux/remoteproc/qcom_camera_icp.h": "02bd119f8ad4e380c5cb477b31088acc244b362d8c8dc60e7794a3c0a0939f93"
}

def fetch_sources(cache_dir):
    os.makedirs(cache_dir, exist_ok=True)
    local = {}
    for rel, sha in FILES_SHA256.items():
        dst = os.path.join(cache_dir, rel)
        ok = False
        if os.path.exists(dst):
            data = open(dst, 'rb').read()
            if hashlib.sha256(data).hexdigest() == sha:
                ok = True
        if not ok:
            url = f'https://raw.githubusercontent.com/Osilvfe/linux/{OSILVFE_REV}/{rel}'
            data = None
            for attempt in range(4):
                try:
                    with urllib.request.urlopen(url, timeout=90) as r:
                        data = r.read()
                    break
                except Exception as e:
                    print(f'retry {rel} ({attempt + 1}): {e}', file=sys.stderr)
            if data is None:
                raise SystemExit(f'failed to download {url}')
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            with open(dst, 'wb') as f:
                f.write(data)
        data = open(dst, 'rb').read()
        got = hashlib.sha256(data).hexdigest()
        if got != sha:
            raise SystemExit(f'SHA-256 mismatch for {rel}: {got} != {sha}')
        local[rel] = data
    return local


def apply_port(kernel_dir, cache_dir):
    local = fetch_sources(cache_dir)

    # Remove stale 7.3-only camss sources that the 7.4 driver does not build.
    camss_dir = os.path.join(kernel_dir, 'drivers/media/platform/qcom/camss')
    if not os.path.isdir(camss_dir):
        raise SystemExit(f'camss directory missing under {kernel_dir}')
    keep = set(CAMSS_FILES)
    for fn in sorted(os.listdir(camss_dir)):
        if (fn.endswith(('.c', '.h')) or fn in ('Makefile', 'Kconfig')) and \
           os.path.join('drivers/media/platform/qcom/camss', fn) not in keep:
            p = os.path.join(camss_dir, fn)
            if os.path.isfile(p):
                os.remove(p)
                print('removed old camss file:', fn)

    for rel, data in local.items():
        dst = os.path.join(kernel_dir, rel)
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        with open(dst, 'wb') as f:
            f.write(data)

    transform_drivers(kernel_dir)

    # Sanity checks
    kc = open(os.path.join(kernel_dir, 'drivers/media/platform/qcom/camss/Kconfig')).read()
    assert 'select GENERIC_PHY_MIPI_DPHY' in kc and 'PHY_QCOM_MIPI_CSI2' not in kc, 'camss Kconfig check failed'
    cci = open(os.path.join(kernel_dir, 'drivers/i2c/busses/i2c-qcom-cci.c')).read()
    assert '.scl_stretch_en = 1' in cci and '.scl_stretch_en = 0,' not in cci, 'CCI stretch check failed'
    dts = open(os.path.join(kernel_dir, 'arch/arm64/boot/dts/qcom/sm8650-oneplus-caihong.dts')).read()
    assert '<457500000>' in dts and '<750000000>' in dts, 'DTS link-frequencies check failed'
    print(f'camera 7.4 stack applied into 7.3 tree ({len(local)} files, {len(local)} sha256 verified)')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('kernel_dir')
    ap.add_argument('--cache-dir', default=os.environ.get('CAMERA_CACHE_DIR', ''))
    args = ap.parse_args()
    kdir = os.path.abspath(args.kernel_dir)
    if not os.path.isdir(kdir):
        raise SystemExit(f'kernel dir not found: {kdir}')
    cache = args.cache_dir or os.path.join(tempfile.gettempdir(), 'pad2-cam73-src')
    apply_port(kdir, os.path.abspath(cache))


if __name__ == '__main__':
    main()
