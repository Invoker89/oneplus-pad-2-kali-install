# Installing Kali Linux on the OnePlus Pad 2 tablet

> **Authorship:** all porting and adaptation of Kali Linux for the OnePlus Pad 2 (research, kernel and driver patches, CI build, debugging and documentation) were performed by an AI agent. The repository owner provided the device for testing and does not claim authorship of the port.

Step-by-step guide to installing native Kali Linux (`kali-rolling`, arm64) on the OnePlus Pad 2 (OPD2403, codename `caihong`, Snapdragon 8 Gen 3 / SM8650) while keeping Android (OxygenOS) and choosing the OS at boot.

**Russian version:** [FULL.ru.md](FULL.ru.md) (short Russian quick-start: [../README.md](../README.md))

> **Only for OPD2403 (`caihong`).** Not suitable for the OnePlus Pad 2 Pro (`OPD2413`, `erhai`) or other devices.
> Everything you do is at your own risk. Never flash OTA images or boot-chain partitions (`xbl*`, `tz`, `abl`, `hyp`, `aop`, `uefi`, `devinfo`, `persist`, `modem*`) and never use EDL: this may cause an irreversible rollback or a brick.

## One repository

Everything is here: `.github/workflows/` (GitHub Actions build), `scripts/`, `config/` (dongle config and firmware), `tools/`, `tests/` and this guide. The repository contains no prebuilt images and no personal data: everyone builds images from their own per-unit data in a private copy.

## What you get

- Kali Linux runs natively (no proot/termux) on a dedicated `linux` partition (ext4, label `caihong-root`), with its own kernel and initramfs on a dedicated `esp` partition (FAT32, 512 MiB). It uses `7.3.0-caihong` from `pad2-linux` with the camera stack from `Osilvfe/linux` (`13eb708bbb65`) ported into it during CI build — no 7.4 kernel or separate 7.4 ESP is needed.
- Android stays on its partitions (`boot_b`, `userdata`, etc.) untouched.
- On boot, the UEFI Shelf menu (`boot_a`) appears: **Kali** (default) or **Android**. The menu waits 15 seconds.
- Working in Kali: display and touch, built-in Wi-Fi 7 (ath12k, 5 GHz), Bluetooth, audio, sensors, USB-C PD charging, USB Wi-Fi dongles (Realtek 8192EU/8812AU/8821AU; the 8821AU combo also has working Bluetooth) via in-tree kernel drivers.
- **Camera:** a single **Camera** desktop icon opens a live libcamera/GStreamer preview with a front (SC820CS, `1632x1224`) / rear (SC1320CS, `2104x1560`) switch button and a rotation button (**180°** by default for both cameras). Stack: **7.3.0-caihong** kernel with the CI-ported 7.4 camera stack (`camss` built-in, `qcom_camera_icp`/`qcom-camera-icp-bps` and `sc820cs`/`sc1320cs`/`gt9772` modules — packed inside `initramfs` and loaded automatically), `libcamera 0.7.2+caihong` built in CI from public `Osilvfe/libcamera` (`b297636af143`), and `CAMERA_ICP.mbn` plus all 5 `bps-striping-*` tables downloaded in CI from public `Osilvfe/caihong-linux-rootfs` with SHA-256 verification into `/usr/lib/firmware/qcom/sm8650/`. A private `camera-stack.tar.gz` is no longer required. Modes verified on hardware: front `1632x1224` and `3264x2448`, rear `2104x1560` and `4208x3120` (NV12 via hardware BPS).
- Pad 2 defaults are baked into `rootfs.img` at build time (`scripts/kali-rootfs-hook.sh`): 30 % brightness at boot, stable USB dongle names (`wlanac`/`wlanac2`/`wlanusb`, built-in stays `wlan0`), rtw88 USB2 mode (`switch_usb_mode=0`), Wi-Fi powersave off, `us,ru` layout with Alt+Shift toggle, `Europe/Moscow` (MSK, UTC+3) timezone, the `Camera` app and a panel-refresh autostart entry for the inherited panel.
- Offline time is restored by the `caihong-rtc-offset` userspace service from the saved UTC delta; PMK8550 `/dev/rtc0` is read-only.
- Sleep is disabled; charging is possible through a USB-C hub with PD.

## Requirements

- OnePlus Pad 2 `OPD2403` (`caihong`) with an already unlocked bootloader (fastboot).
- A computer with a USB 2.0 cable/hub (USB 3 can crash ABL in fastboot), `fastboot`, `adb`, `python3`.
- A full original backup of partitions and a matching OxygenOS OTA of your exact version — for rollbacks and for extracting your own (per-unit) binaries.
- A GitHub account and a private copy of this repository (**Use this template → Private**): the kernel/rootfs/ESP build runs in GitHub Actions (ARM64 runners); no local cross-compilation is needed.
- About an hour of time and stable power.

## First-steps checklist

- [ ] Confirm the device is a **OnePlus Pad 2 `OPD2403` (`caihong`)**, not a Pad 2 Pro `OPD2413`.
- [ ] Make and verify a full partition/GPT backup and keep the OxygenOS OTA of your exact version.
- [ ] Unlock the bootloader (if not done yet) and get root ADB for the backup following `conasg/pad2-os/docs/INSTALL.md`.
- [ ] Create a private copy of this repository (**Use this template → Create a new repository → Private**) and enable Actions + Workflow permissions: Read and write in it.
- [ ] Create a release `pad2-artifacts`, upload `pad2-backup.tar` (or `.part-*` parts) and the OTA (as `OTA.zip.part-*` parts or via `ota_url`), run `pad2-kali-blobs-prepare`, and add your `ssh-public-key.pub`.
- [ ] Run `pad2-kali-all`, download `rootfs.img`, `esp-native-dbg.img`, `pad2-uefi-shelf-avb.img` and the GPT images, and verify sha256.
- [ ] Write the GPT as described in "Partition layout", flash `rootfs.img` and `esp-native-dbg.img`, run `fastboot -w`, and boot Android once.
- [ ] Flash `pad2-uefi-shelf-avb.img` to `boot_a` after testing with `fastboot boot`, boot Kali and run `sudo resize2fs /dev/disk/by-partlabel/linux`.
- [ ] Disable OxygenOS OTA updates as described in "Disabling OxygenOS OTA updates".

## Safety and backups (before any writes)

Save and verify sha256 of:
- `boot_a.img` (original), GPT `sda-gpt-primary.img` / `sda-gpt-backup.img`, `recovery_a`;
- your OxygenOS OTA archive;
- per-unit data without which some nodes will not work: `pad2-blobs.tar` (firmware, sensors, calibration, stock boot, `bt_bdaddr`, `wlan_mac`, etc.) assembled from your own device (another unit's blobs will not fit).
- **Do not publish** or commit these artifacts: they are personal/calibration data of your unit.
- Boot-chain partitions (`xbl*`, `tz`, `abl`, `hyp`, `aop`, `uefi`, `devinfo`, `persist`, `modem*`) are never modified or flashed.

## Building images in GitHub Actions

All build files live in this same repository: `.github/workflows/`, `scripts/`, `config/` (`usb-dongles.fragment` and `config/firmware/`), `tools/`, `tests/`. The public repository contains no prebuilt images and no personal data; detailed build instructions are in [BUILD.ru.md](BUILD.ru.md).

In short:

> For a normal build, a single workflow is enough — **`pad2-kali-all`**: it runs `pad2-kali-build` (step 3) and, after it succeeds, automatically runs `pad2-kali-native-esp` (step 4). The separate workflows remain available for partial rebuilds.

1. Create a **private copy** of the build repository: on its page click **Use this template → Create a new repository** and choose **Private**. In the copy's settings enable **Actions** and under *Settings → Actions → General → Workflow permissions* select **Read and write permissions** (the workflows publish results to the `pad2-artifacts` release). Never upload your backups or blobs to the public repository.
2. Prepare your own per-unit data following `conasg/pad2-os/docs/INSTALL.md` (section 2): backup of partitions and GPT (`pad2-backup/`) and the full OxygenOS OTA of your version. **Quick path:** create `pad2-backup.tar` (`tar -C <parent> -cf pad2-backup.tar pad2-backup`), split `pad2-backup.tar` and `OTA.zip` into parts if needed with `split -b 1900M -d -a 2 … .part-`, create a release tagged `pad2-artifacts` in your private copy, upload `pad2-backup.tar` (or its parts) and `OTA.zip.part-*` (or pass a direct OTA link via `ota_url`), and run the **`pad2-kali-blobs-prepare`** workflow — it will build `pad2-blobs.tar` + `.sha256` and extract `sda-gpt-primary.img`/`sda-gpt-backup.img` into the release. Then add your **public** SSH key `ssh-public-key.pub`. **Manual path:** `extract-blobs.sh` + `tools/prepare-inputs.sh --upload …` from the build repository.
3. Run the **`pad2-kali-build`** workflow (or just **`pad2-kali-all`**, which runs steps 3–4 at once). Defaults: `kali-linux-default,kali-desktop-xfce,xfce4-xkb-plugin,xserver-xorg-input-synaptics,onboard,x11-utils,gnome-network-displays,dnsmasq-base,nftables,iptables,avahi-daemon,xdg-desktop-portal,xdg-desktop-portal-gtk,xdg-desktop-portal-xapp,gstreamer1.0-plugins-good,gstreamer1.0-plugins-bad,gstreamer1.0-plugins-ugly,gstreamer1.0-libav,gstreamer1.0-tools,gstreamer1.0-pipewire,xserver-xorg-input-libinput,xserver-xorg-video-fbdev,xinput,imagemagick`, `linux` 180 GiB, rootfs 16G, `publish_release=true`. It validates the inputs (files present, sha256, SSH key format) and builds the rootfs (`rootfs.img.zst` in artifact `pad2-kali-arm64-<run_id>`), the UEFI Shelf (`pad2-uefi-shelf-avb.img`), GPT images, UKI and `esp-layout.json` in the `pad2-artifacts` release. The first run takes ~1–1.5 hours (kernel ~45–50 minutes); later runs are faster.
4. Run the **`pad2-kali-native-esp`** workflow (this step already runs automatically in `pad2-kali-all`). If you pass `bt_bdaddr` (`AA:BB:CC:DD:EE:FF`), it is written into the DTB; otherwise the address is taken from `unit/bt_bdaddr` inside your `pad2-blobs.tar` (or from a local `config/bt_bdaddr`). The address is validated at the very start of the workflow, before the kernel build. The workflow builds the working ESP for the Shelf menu: `esp-native-dbg.img.xz` and `SHA256SUMS.native` in the `pad2-artifacts` release.
5. Download the final files and verify sha256 against `SHA256SUMS` / `SHA256SUMS.native`:
   - `rootfs.img` — split `rootfs.img.zst.part-*` from the `pad2-artifacts` release (reassemble and decompress: `cat rootfs.img.zst.part-* > rootfs.img.zst && zstd -d rootfs.img.zst -o rootfs.img`);
   - `esp-native-dbg.img` — decompress `esp-native-dbg.img.xz` from the release (`xz -d esp-native-dbg.img.xz`);
   - `pad2-uefi-shelf-avb.img`, `sda-gpt-primary-new.img`, `sda-gpt-backup-new.img` — from the `pad2-artifacts` release.

The `pad2-kali-native-esp` workflow builds the `7.3.0-caihong` kernel from `conasg/pad2-linux` (pinned commit from `pad2-os/kernel.lock`) with `config/usb-dongles.fragment` and `config/camera-7.3.fragment` plus `scripts/patch-kernel-logs.py`, `scripts/patch-pogo-touchpad.py` and `scripts/patch-camera-73.py` (kernel cache key `caihong-kernel-v8-...` hashes all of these), the panel module `panel_novatek_nt36532.ko` with `scripts/patch-nt36532.py`, the initramfs with `config/firmware/`, the splash and `pad2.dtb` (ramoops + Bluetooth address). The `pad2-kali-build` workflow builds the Kali rootfs (`kali-rolling` arm64, mmdebstrap) with pad2-os services/modules and our settings from `scripts/kali-rootfs-hook.sh`, the UEFI Shelf from `pad2-os`, and the UKI. Camera modules are built right into the 7.3 kernel (`camss` built-in, the rest as `=m` inside `initramfs`), and `kali-rootfs-hook.sh` installs libcamera and firmware into `/opt/caihong-camera-test` and `/usr/lib/firmware`. `native-esp` builds a consistent `Image.efi`/`pad2.dtb`/`initrd.gz`/`cmdline.utf16`/`LINUX.BIN` set inside `esp-native-dbg.img` (flash to `esp` with `fastboot flash esp` or `dd`). Additional workflows (`pad2-kali-layout`, `pad2-kali-publish-rootfs`, `pad2-kali-blobs-prepare`), the `tools/prepare-inputs.sh` helper and troubleshooting are described in [BUILD.ru.md](BUILD.ru.md).

## Partition layout

The new GPT is generated by `conasg/pad2-os`:

```
gpt-linux.py make --gib 180 --esp-mib 512
```

- `linux` — 180 GiB (ext4 `caihong-root`, new partition);
- `esp` — 512 MiB (FAT32, 4096-byte sectors, new partition);
- `userdata` is shrunk (at least 16 GiB left for Android).

**GPT and ESP are generated together**: the ESP stores the start LBA and GUID of the `linux` partition (`BOOT0.BIN`); if you change `--gib`, rebuild the ESP image too.

Writing the GPT is done from the shell of the UEFI Shelf initramfs (USB-gadget network `172.16.42.1`, `telnet 172.16.42.1`) or from a root shell in OrangeFox:

1. `blockdev --getss --getsz /dev/sda` → `4096` and `990289920`;
2. `dd` the two ranges (primary/backup) from `sda-gpt-primary-new.img` / `sda-gpt-backup-new.img` using the commands printed by `gpt-linux.py make`;
3. `blockdev --rereadpt` (or `partx -u`), read both ranges back — sha256 must match;
4. `reboot -f bootloader`; if ABL refuses, do a hard reset.

> **Important — UFS block letters change across boots:** inside booted Kali, the internal UFS disk letter **can change between boots** (`sda` ↔ `sdb`: an 8‑MB service LUN may become `/dev/sda` while the 472‑GB user UFS becomes `/dev/sdb`, or vice versa). Never hardcode `/dev/sda16` in scripts or manual commands inside Kali: always resolve the ESP via **`/dev/disk/by-label/PAD2ESP`** (or `findfs LABEL=PAD2ESP`) and verify its partition size (`537899008` bytes) and contents before writing. The UEFI Shelf initramfs shell has its own naming — check `/proc/partitions` and `blockdev --getss --getsz` (logical sector `4096` expected).

## Installation

### 1. Flash rootfs and ESP (fastboot)

```
adb reboot bootloader
fastboot getvar current-slot          # expect a
fastboot getvar partition-size:linux  # 188743680 KiB (180 GiB)
fastboot flash linux rootfs.img
fastboot flash esp   esp-native-dbg.img
fastboot -w
```

After `fastboot -w`, boot Android once — make sure OxygenOS starts (userdata was recreated for the smaller size).

### 2. Shelf in boot_a

```
fastboot boot pad2-uefi-shelf-avb.img      # first a RAM boot to check the menu
# after verifying that the Kali/Android menu appears and Android boots:
fastboot flash boot_a pad2-uefi-shelf-avb.img
```

We do not touch `boot_b` or other partitions. Menu: Kali (default, 15 s timeout) / Android. Control from Kali: `caihong-boot default linux|android`, `caihong-boot restart android`.

### 3. First boot into Kali

- Default credentials: `kali` / `kali` — change the password (`passwd`), add your SSH key to `~/.ssh/authorized_keys`.
- Grow the filesystem to the whole partition: `sudo resize2fs /dev/disk/by-partlabel/linux`.
- Check: `systemctl --failed`, display/touch, Wi-Fi, audio, Bluetooth, charging.

## Updating ESP without fastboot (from Kali)

```
scp esp-native-dbg-<run>.img.xz kali@<ip>:/tmp/esp-new.img.xz
# on the tablet, under sudo:
dd if=<img> of=/dev/disk/by-partlabel/esp bs=4M conv=fsync
cmp -n <size> <img> /dev/disk/by-partlabel/esp
fsck.fat -n /dev/disk/by-partlabel/esp
```

This updates the kernel/initramfs/firmware in ESP without reinstalling the rootfs. Verify the image sha256 before `dd`; the flash must be done while ESP is unmounted.

## Backing up `/home`, resetting Kali and returning to a clean state

Linux has no "factory reset" button like Android or Windows. In our layout the clean state of Kali is the original `rootfs.img` flashed into the `linux` partition; ESP, GPT and Android are not touched. Back up your files and settings first.

### 0. Keep a reserve before reinstalling

Reinstalling Kali means writing a new `rootfs.img` into the `linux` partition (the whole rootfs is replaced). Before flashing, keep on your computer or USB stick:
- the old working images: `rootfs.img`, `esp-native-dbg.img`, `pad2-uefi-shelf-avb.img`, `sda-gpt-primary-new.img`, `sda-gpt-backup-new.img` and the full per-unit partition backup (`pad2-backup/`);
- archives of `/home/kali` and your settings from `/etc` (commands in the next item).

If the new image does not suit you, flash the old `rootfs.img` (and the old ESP if needed) back — Android and GPT are not affected.

### 1. Save `/home/kali` and ESP

```bash
# on the tablet in Kali: archive of the home directory
tar -C /home -czf /tmp/kali-home-$(date +%F).tar.gz kali
# copy the archive to your computer (while it is still on the tablet!)
scp /tmp/kali-home-*.tar.gz <user>@<pc>:/backup/
# or sync the whole directory:
rsync -aH /home/kali/ <user>@<pc>:/backup/kali-home/

# optional — ESP backup (your Bluetooth address is stored in the DTB)
sudo dd if=/dev/disk/by-partlabel/esp of=/tmp/esp-backup.img bs=4M status=progress
scp /tmp/esp-backup.img <user>@<pc>:/backup/

# optional — your /etc customisations (touchpad, keyboard module, services, polkit)
sudo tar -C /etc -czf /tmp/kali-etc-$(date +%F).tar.gz \
  X11/xorg.conf.d systemd/system polkit-1/rules.d 2>/dev/null || true
scp /tmp/kali-etc-*.tar.gz <user>@<pc>:/backup/
```

If your tablet has other custom files under `/etc` (for example `/etc/pad2-pogo-kbd/` or your own udev/NetworkManager rules), add them to the `tar` command or archive the whole `/etc`. The helper `sudo bash tools/backup-kali-userdata.sh` collects `/home/kali` and the selected `/etc` directories into `/tmp/pad2-backup-<date>/` with `SHA256SUMS`.

`/tmp` is cleared on reboot, so copy the archive to your computer/USB stick before flashing.

### 2. Flash a clean `rootfs.img`

From the computer, while the tablet is in Kali (or in Android — the same idea):

```bash
adb reboot bootloader
fastboot getvar current-slot          # expect a
fastboot flash linux rootfs.img       # ONLY the linux partition; Android and ESP are untouched
fastboot reboot
```

> **Do not run `fastboot -w` to reset Kali** — that command wipes Android `userdata`, not the `linux` partition. It is only needed if you deliberately want to clear Android data (it does not affect Kali).
> Do not flash OTA images or boot-chain partitions; after the reset boot Android again and verify that OTA updates are still disabled.

After the first Kali boot (default credentials `kali` / `kali`, unless you changed them in the build):

```bash
sudo resize2fs /dev/disk/by-partlabel/linux
```

If `rootfs.img` was built from our `pad2-kali-build` template, all Pad 2 settings (brightness, dongle udev names, rtw88 USB2 mode, Wi-Fi powersave off, `us,ru` layout) are already inside; no manual setup is needed. Your public SSH key from the build is also already added to `~/.ssh/authorized_keys`.

### 3. Restore files from the backup

```bash
scp <user>@<pc>:/backup/kali-home-YYYY-MM-DD.tar.gz /tmp/
sudo tar -C / -xzf /tmp/kali-home-YYYY-MM-DD.tar.gz
sudo chown -R kali:kali /home/kali
```

### 4. Resetting Android only (if needed)

Android is reset with its own tools (for example `fastboot -w` or via recovery) — this clears only Android `userdata`; the Kali `linux` partition and ESP stay in place. **Still do not install OxygenOS OTA updates after that** (anti-rollback).

## Wi-Fi: 5 GHz and USB dongles

Interface names are fixed by udev rules (`/etc/udev/rules.d/70-rtl8xxxu-name.rules`, `70-rtw88-name.rules`):

| Interface | Device / driver | Bands |
| --- | --- | --- |
| `wlan0` | built-in Qualcomm `ath12k` | 2.4 + 5 GHz (Wi-Fi 7) |
| `wlanac` | Tenda U12 `2604:0012`, `rtw88_8812au` | 2.4 + 5 GHz, USB2 mode |
| `wlanac2` | combo `0bda:0823`, `rtw88_8821au` | 2.4 + 5 GHz (+ Bluetooth) |
| `wlanusb` | `0bda:818b`, `rtl8xxxu` | 2.4 GHz only |

Bind NetworkManager profiles to interface names (`connection.interface-name`) and set priorities so dongles do not hijack the built-in Wi-Fi profile. For USB dongles it is convenient to set `ipv4.never-default yes` and a metric of 700+, so the default route stays on the built-in adapter. Specific profile names and network settings are individual.

Diagnostics:

```
iw dev wlan0 link
iw dev wlan0 get power_save        # should be off
nmcli -t -f DEVICE,STATE,CONNECTION device | grep wlan
ping -I wlan0 -c 100 -W 2 -i 0.2 <gateway IP>
```

Measurements on our unit (5 GHz, ordinary air):

- `wlan0` (built-in `ath12k`, VHT 2×2, 173/173 Mbit/s, −55…−60 dBm): 100 pings — 0 % loss, min/avg/max = 1.9 / 6.5 / 42 ms (after warm-up, 30 pings: avg 3.1, max 5.6 ms). On 2.4 GHz under the same conditions there were up to 3 % loss and avg 23–100 ms — the built-in Wi-Fi is better kept on 5 GHz.
- `wlanac2` (8821AU combo, VHT 1×1, −68 dBm): 100 pings — 0 % loss, min/avg/max = 1.0 / 2.9 / 59 ms (1 packet ≥ 50 ms).
- `wlanac` (Tenda U12, 8812AU, VHT 2×2, −54 dBm): 10 pings — 0 % loss, avg ~36 ms, max 293 ms (measured right after connecting).

Conclusions:

- the main Wi-Fi is the built-in `wlan0` on 5 GHz; connect USB dongles as a backup/extra channel with `never-default` and a high metric so the default route stays with the built-in adapter;
- occasional RTT spikes (up to ~50–300 ms) with 0 % loss are a normal feature of shared air; measure after association has settled;
- keep the Tenda U12 in USB2 mode (`/etc/modprobe.d/rtw88-usb-usb2.conf`: `options rtw88_usb switch_usb_mode=0`): on the tablet's USB3 bus it may hit EPROTO/resets;
- RTL8192EU (`wlanusb`) is 2.4 GHz only.

## Miracast: casting to a TV

The image includes screen casting to a TV/Miracast sink (tested with a generic Miracast TV dongle):

- the desktop has a **"Cast to TV (Miracast)"** shortcut and the top Xfce panel has a monitor icon (launcher `2400`); both run `/usr/local/bin/pad2-miracast`;
- the wrapper starts the patched `/opt/pad2-miracast/bin/gnome-network-displays` with the maximum tested defaults: `PAD2_WFD_RES=1920x1080@30`, `PAD2_WFD_BITRATE=4096` (kbit/s);
- the **Network Displays** window opens with the sink list: select your TV dongle and wait a few seconds.

Things to know:

- P2P uses the 2.4 GHz channel 6; the tablet can stay connected to its normal 5 GHz Wi-Fi at the same time;
- if the sink is not found, make sure it is powered on and nobody else is casting to it, then launch the shortcut again;
- the image installs `gnome-network-displays`, `dnsmasq-base`, `nftables`, `iptables`, `avahi-daemon`, `xdg-desktop-portal`, `xdg-desktop-portal-gtk`, `xdg-desktop-portal-xapp`, `gstreamer1.0-plugins-good`, `gstreamer1.0-plugins-bad`, `gstreamer1.0-plugins-ugly`, `gstreamer1.0-libav`, `gstreamer1.0-tools`, `gstreamer1.0-pipewire`; the polkit rule `/etc/polkit-1/rules.d/50-nm-kali.rules` lets user `kali` manage NetworkManager without a password prompt;
- the patched `gnome-network-displays` is built in CI from 0.99.0 sources by `scripts/build-pad2-miracast.sh` and `scripts/patch-gnome-network-displays.py` (it reads `PAD2_WFD_RES` and `PAD2_WFD_BITRATE`); the compiled binary is not committed to the public repo, it is baked into `rootfs.img`;
- to experiment with quality: `sudo env PAD2_WFD_RES=1280x720@60 PAD2_WFD_BITRATE=4096 /usr/local/bin/pad2-miracast`;
- **Lag:** our TV dongle (generic ONE PRO kit, board `MATE_DT257W_RX_V06`, Actions-Micro AM8268D SoC) shows noticeable lag; 1080p/720p, 60/30 fps, 5 GHz and disabling the compositor did not help. There is no public dongle firmware, so **the dongle is not reflashed**. This is a limitation of the wireless Miracast dongle, not Kali. A lag-free alternative is wired USB-C to HDMI/DisplayPort, but DP alt-mode is not implemented on the Pad 2 yet (see "Limitations").

## Onboard on-screen keyboard

- the `onboard` package starts minimised in the tray (`show-status-icon=true`, `start-minimized=true` in `/usr/share/glib-2.0/schemas/99-pad2-kali.gschema.override`), autostart is `~/.config/autostart/onboard.desktop`;
- after an Xfce panel restart (`xfce4-panel --restart`) the Onboard tray icon sometimes gets lost; the user service `onboard-panel-guard.service` (script `/usr/local/bin/onboard-panel-guard.sh`) watches the panel PID, restarts Onboard and hides the keyboard again if it was hidden;
- check/restart manually: `systemctl --user status onboard-panel-guard.service`, `systemctl --user restart onboard-panel-guard.service`.

## Disabling OxygenOS OTA updates (anti-rollback)

After installing the Shelf in `boot_a` and changing the partition layout, OxygenOS OTA updates must not be installed: an update may overwrite the bootloader/layout or lead to an irreversible rollback. Automatic updates should be disabled.

Connect to the booted Android via ADB (USB or Wi-Fi: enable "Wireless debugging", then `adb pair <IP>:<pairing port> <code>` and `adb connect <IP>:<connect port>`; the pairing and connection ports are different). First make sure this is the right device:

```
adb shell getprop ro.product.model    # must be OPD2403
```

Disable (all reversible):

```
adb shell settings put global ota_disable_automatic_update 1
adb shell pm suspend --user 0 com.oplus.romupdate
adb shell am force-stop com.oplus.ota
```

Verify:

```
adb shell settings get global ota_disable_automatic_update   # 1
adb shell settings get global can_update_at_night             # 0
adb shell dumpsys package com.oplus.romupdate | grep 'User 0:' # suspended=true
```

- `ota_disable_automatic_update=1` — system flag disabling automatic OTA;
- `pm suspend --user 0 com.oplus.romupdate` — suspends the background update service (`suspended=true`);
- `am force-stop com.oplus.ota` — stops the "System update" app.

**OxygenOS 16 limitation:** the `com.oplus.ota` package is protected by the vendor. Through ADB shell without root it cannot be disabled (`pm disable-user --user 0 com.oplus.ota` returns `new state: default`), suspended (`pm suspend` → `false`, `isWhiteApp: true`), uninstalled for user 0 (`pm uninstall --user 0 com.oplus.ota` → `DELETE_FAILED_INTERNAL_ERROR`) or hidden (`pm hide` → `SecurityException`, requires `MANAGE_USERS`). `com.oplus.cota` is usually disabled already. Therefore, additionally do not press "Download and install" in the "System update" app/OxygenOS settings and turn off auto-update there if available.

Restore the previous state (if ever needed):

```
adb shell settings put global ota_disable_automatic_update 0
adb shell pm unsuspend --user 0 com.oplus.romupdate
```

Tested on `OPD2403_16.0.5.1302(EX01)`; package names may differ on other OxygenOS versions — check with `adb shell pm list packages | grep -iE 'ota|rom'`.

## Our tweaks (what was needed for the Pad 2)

The settings in this section (brightness, dongle udev names, `switch_usb_mode=0`, Wi-Fi powersave off, `us,ru` layout, synaptics touchpad, Miracast, Onboard) are applied automatically when building `rootfs.img` by `scripts/kali-rootfs-hook.sh` — no manual steps are needed.

- **Panel** (`scripts/patch-nt36532.py`): a panel left enabled by the bootloader is re-initialised by a power cycle in `prepare()` (otherwise noise/bands appear). Parameter `full_init_on_inherit=1`.
- **Brightness**: after a reboot `systemd-backlight` could restore the minimum step (409/2047, a "black screen"). Fix: mask `systemd-backlight@backlight:ktz8866-backlight.service` and set 30 % (614) at boot with `brightness-init.service`.
- **Quiet boot logs** (`scripts/patch-kernel-logs.py`): `splash: timing engines did not stop…`, `bootloader display NOT stopped`, and a lone `dsi_err_worker status=4` (FIFO) are demoted to debug; `unbalanced disables for vsn_5p5` is fixed by balancing `regulator_bulk_enable`/`disable` in the panel patch.
- **Wi-Fi USB dongles**: `RTL8XXXU`, `RTW88_8812AU`, `RTW88_8821AU` are enabled in the kernel config (`config/usb-dongles.fragment`), firmware is bundled into the initramfs (`config/firmware/`). Result:
  - `0bda:818b` (RTL8192EU) → `rtl8xxxu` → `wlanusb`;
  - `2604:0012` (Tenda U12, RTL8812AU) → `rtw88_8812au` → `wlanac`, with `options rtw88_usb switch_usb_mode=0` (`/etc/modprobe.d/rtw88-usb-usb2.conf`) — the dongle is unstable on the tablet's USB3 bus but works in USB2;
  - `0bda:0823` (RTL8821AU combo) → `rtw88_8821au` → `wlanac2`; its Bluetooth part (RTL8821A) → `btrtl`: `rtl8821a_fw.bin` and `rtl8821a_config.bin` (from `firmware-realtek`) are placed in `config/firmware/rtl_bt/`, after which a second Realtek controller appears in `bluetoothctl list` next to the built-in QCA one.
  - udev rules: `70-rtl8xxxu-name.rules`, `70-rtw88-name.rules`; NetworkManager profiles are bound to interface names; `wlan0` always stays with the built-in ath12k.
  - Vendor OOT drivers (`88XXau`, `8192eu`) are not used: on this tablet they cause a silent reset (blacklisted).
- **Keyboard**: Russian layout — `/etc/default/keyboard` (`XKBLAYOUT="us,ru"`, `XKBOPTIONS="grp:alt_shift_toggle"`) + the xfconf channel `keyboard-layout` (`XkbLayout` `us,ru`, `XkbOptions` `grp:alt_shift_toggle`).
- **Original Smart Keyboard + touchpad (OPK2402, pogo pins)**: the pad2-linux kernel driver `oneplus-pogo-kbd` expects firmware KA026_A_1.5.7; older KA026_A_1.5.2 inserts two extra timestamp bytes before count/buttons (`5n+4` instead of `5n+2`). `scripts/patch-pogo-touchpad.py` (applied in the kernel build workflows) accepts both layouts. For laptop-style behaviour the rootfs includes `xserver-xorg-input-synaptics` and `/etc/X11/xorg.conf.d/80-oneplus-pogo-touchpad.conf`: one-finger tap = left click, bottom-right corner tap = right click, two-finger drag = scroll, two/three-finger taps disabled, tuned pointer speed (`MinSpeed 1.1`, `MaxSpeed 1.95`, `AccelFactor 0.07`). In a fresh image the patched module is already in the kernel/initramfs; on an existing installation without reflashing you can put it at `/etc/pad2-pogo-kbd/oneplus-pogo-kbd.ko` and load it with `pad2-pogo-module.service` before udev runs.
- **X11 appearance and keyboard** (`config/kali/home/`, `scripts/kali-rootfs-hook.sh`): the image installs `xserver-xorg-input-libinput`, `xinput`, `xserver-xorg-video-fbdev`; without `libinput` Xorg logs `No input driver specified, ignoring this device` for the Smart Keyboard and the keys do not work (the touchpad still works via synaptics). The old Xfce settings are restored: 2x scaling (`/Gdk/WindowScalingFactor=2`), `Xft/DPI=110`, panel with launchers and Miracast, Kali wallpaper, qterminal, autostart (`caihong-no-blank`, `blueman-applet`, `onboard`, disabled screensaver), `QT_SCALE_FACTOR=2` in `/etc/environment`, `Kali-Dark/xfwm4` theme PNGs scaled 2x (original in `/usr/share/themes/Kali-Dark.orig`), and the `50-nm-wifi-scan-kali.rules` polkit rule.
- **Miracast** (`scripts/build-pad2-miracast.sh`, `scripts/patch-gnome-network-displays.py`, `config/kali/`): CI builds patched `gnome-network-displays` with `PAD2_WFD_RES`/`PAD2_WFD_BITRATE` support; the `/usr/local/bin/pad2-miracast` wrapper, desktop shortcut and Xfce panel launcher `2400`, NetworkManager polkit rule and Miracast packages are baked into `rootfs.img`.
- **Onboard**: the `onboard-panel-guard.service` guard + `/usr/local/bin/onboard-panel-guard.sh` script, autostart of the minimised keyboard and the gschema override are baked into the image.
- **Initialisation**: the initramfs mounts a tmpfs over `/usr/lib/modules` and `/usr/lib/firmware` (merging initramfs and rootfs), brings up the USB-gadget network `172.16.42.1` for debugging, then `switch_root`s into the rootfs with the ext4 label `caihong-root`.

## If something goes wrong

Typical build workflow errors (more details in [BUILD.ru.md](BUILD.ru.md)):

- **`release not found` / `failed to download ... from release pad2-artifacts`** — the private copy has no release tagged `pad2-artifacts` or it lacks files. Create the release: *Releases → Draft a new release → tag `pad2-artifacts` → Publish release*; for `pad2-kali-build`/`pad2-kali-native-esp` the release must contain `pad2-blobs.tar`, `pad2-blobs.tar.sha256`, `sda-gpt-primary.img`, `sda-gpt-backup.img`, `ssh-public-key.pub` (and `esp-layout.json`, published by `pad2-kali-build`, for `pad2-kali-native-esp`).
- **`pad2-kali-blobs-prepare`: `pad2-backup.tar` or `OTA.zip` not found** — upload `pad2-backup.tar` (an archive of the `pad2-backup` directory, created with `tar -C <parent> -cf pad2-backup.tar pad2-backup`) or its `pad2-backup.tar.part-*` parts, and `OTA.zip.part-*` (or set `ota_url`) to the release. Split large files with `split -b 1900M -d -a 2 <file> <file>.part-`.
- **`partitions/persist.img not found in pad2-backup.tar`** — the archive was not made from the `pad2-backup` directory or the backup is incomplete; recreate `pad2-backup` with `backup_partitions.sh`/`collect_inventory.sh`.
- **`sha256sum -c` fails (`SHA256SUMS` of the backup or `pad2-blobs.tar`)** — the file is corrupted or was rebuilt without updating `.sha256`: repeat the backup, or rerun `pad2-kali-blobs-prepare` / `tools/prepare-inputs.sh --upload` for the blobs.
- **`ssh-public-key.pub does not look like a public SSH key`** — a private key or a non-`.pub` file was uploaded; check with `ssh-keygen -l -f ssh-public-key.pub` and upload `~/.ssh/pad2_kali_ed25519.pub` as `ssh-public-key.pub`.
- **`Bluetooth address is missing or has an invalid format`** — pass `bt_bdaddr` (`AA:BB:CC:DD:EE:FF`) when running `pad2-kali-native-esp`/`pad2-kali-all`, or add `unit/bt_bdaddr` to `pad2-blobs.tar`. The address is validated at the start of the workflow, before building the kernel.
- **`esp-layout.json is corrupted or not JSON` / file missing** — first complete `pad2-kali-build` (or `pad2-kali-all`) successfully: it publishes `esp-layout.json` to the release; after `pad2-kali-layout`, always rerun `pad2-kali-native-esp`.
- **Workflow fails when creating/uploading the release (`403`/`Resource not accessible`) or does not start** — enable Actions and select **Read and write permissions** under *Settings → Actions → General → Workflow permissions*; also check your Actions limits for the private copy.
- **The first `pad2-kali-build`/`pad2-kali-all` run takes ~1–1.5 hours** — that is normal: it builds the kernel (~45–50 minutes) and rootfs; later runs use the cache. `pad2-kali-native-esp` without a kernel cache also takes ~45–50 minutes, with the cache — a few minutes.
- **`gpt-linux.py check` fails** — the uploaded `sda-gpt-primary.img`/`sda-gpt-backup.img` are not the originals or are damaged; use dumps from your verified backup.
- **The tablet is not visible in `adb`/`fastboot`** — check the cable/USB 2.0 port (USB 3 in fastboot may crash ABL), drivers and the debugging authorization; use `fastboot devices` in fastboot, `adb devices` in Android.
- **Public repository and privacy** — do not make your copy public after uploading per-unit files and do not attach `pad2-blobs.tar`, GPT dumps, OTA or your images to issues or releases of public repositories.

## Limitations

These are known hardware/upstream limitations, not installation errors:

- **Miracast** — works, but our TV dongle has noticeable lag; quality settings (1080p/720p, 60/30 fps, 5 GHz) do not remove it, and there is no public dongle firmware — the dongle is not reflashed. Lag-free output needs wired USB-C to HDMI/DP, but DP alt-mode is not implemented yet (next item).
- **Camera** — runs on kernel `7.3.0-caihong` with the CI-ported 7.4 camera stack (`camss`, BPS, ICP and sensors); `camera-stack.tar.gz` and a 7.4 kernel are not needed by the build scripts. To upgrade an existing install from the 7.4-camera-kernel setup, flash **both `rootfs.img` and the new `esp-native-dbg.img`** (camera modules live inside `initrd.gz` on the ESP, not only in the rootfs — initramfs mounts tmpfs over `/usr/lib/modules` and copies its own bundled `/lib/modules` there on boot). Rollback is `fastboot flash esp` of a previous working `esp-native-dbg.img`. Note for manual ESP file updates: Shelf verifies `LINUX.BIN` (sizes and SHA-256 of `Image.efi`, `pad2.dtb`, `initrd.gz`, `cmdline.utf16` + CRC32). After replacing any of those files, regenerate `LINUX.BIN` (`pad2-os/uefi/boot/prepare-linux-manifest.py`), otherwise boot stops with `Image.efi failed (Compromised Data)`.
- **USB-C DisplayPort alt-mode** — does not work; it needs separate `msm` DP + UCSI + DTS work. Charging, USB data and USB hubs work.
- **No writable hardware RTC** — PMK8550 is read-only per `docs/SAFETY.md`; offline time is restored by the `caihong-rtc-offset` userspace service from `/var/lib/caihong-rtc/offset`, and synced over NTP when the network is available.
- **Sleep is disabled** — the tablet does not enter deep sleep; mind the battery drain.
- **Charging together with a USB dongle** — only through a USB-C hub with a PD input; a simple passive "2-in-1" splitter does not work (the port switches host/sink role and the USB bus resets).
- **`com.oplus.ota` in OxygenOS 16 is vendor-protected** — without root it cannot be disabled, suspended, uninstalled for user 0 or hidden via ADB shell (verified: `pm disable-user` → `default`, `pm suspend` → `false`, `pm uninstall --user 0` → `DELETE_FAILED_INTERNAL_ERROR`, `pm hide` → `SecurityException`). Therefore OTA is disabled as far as possible without root: `ota_disable_automatic_update=1`, `com.oplus.romupdate` suspended, `com.oplus.ota` stopped; do not press "Download and install" manually.
- **Do not install OTA updates after installation** (anti-rollback) — see "Disabling OxygenOS OTA updates".

## Rollback

- Restore Android boot: `fastboot flash boot_a <original boot_a.img>` (from Android: `adb reboot bootloader`).
- Restore the previous ESP: flash the previous `esp-native-dbg-*.img` with the same `dd`/`fastboot flash esp`.
- Restore GPT/userdata: original GPT dumps + `fastboot -w` (userdata will be erased).
- Do not use EDL.

## Links

- `conasg/pad2-os` — UEFI Shelf, pad2 scripts (`gpt-linux.py`, build‑*), blobs.
- `conasg/pad2-linux` - 7.3 kernel for caihong.
- `Osilvfe/linux` - GPL camera driver sources (7.4, commit `13eb708bbb65`), ported into 7.3 by `scripts/patch-camera-73.py`.
- `Osilvfe/libcamera` - public `libcamera 0.7.2+caihong` sources (commit `b297636af143`) built by CI via `scripts/build-libcamera-caihong.sh`.
- `Osilvfe/caihong-linux-rootfs` - public source of `CAMERA_ICP.mbn` and `bps-striping-*` tables (`scripts/fetch-camera-firmware.sh`).
- [Invoker89/oneplus-pad-2-kali-install](https://github.com/Invoker89/oneplus-pad-2-kali-install) — this repository: guide and build files (workflows, scripts, patches, kernel config and dongle firmware); per-unit data is not included.
- Russian quick-start: [../README.md](../README.md); full Russian guide: [FULL.ru.md](FULL.ru.md).
