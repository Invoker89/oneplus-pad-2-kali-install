# Kali Linux on the OnePlus Pad 2 — a simple guide

[![CI](https://github.com/Invoker89/oneplus-pad-2-kali-install/actions/workflows/pad2-kali-ci.yml/badge.svg)](https://github.com/Invoker89/oneplus-pad-2-kali-install/actions/workflows/pad2-kali-ci.yml)
[![License: GPL-2.0-only](https://img.shields.io/badge/license-GPL--2.0--only-blue.svg)](LICENSE)

> **Authorship:** all porting and adaptation of Kali Linux for the OnePlus Pad 2 (research, kernel and driver patches, CI build, debugging and documentation) were performed by an AI agent. The repository owner provided the device for testing and does not claim authorship of the port.

**Languages:** [Русский](README.md) · [हिन्दी](README.hi.md)

This repository contains **everything in one place**: the guide, GitHub Actions build files, scripts, patches, kernel config and firmware for USB dongles. You do not need to look for anything in other repositories.

> ⚠️ **Only for the OnePlus Pad 2 `OPD2403` (`caihong`, Snapdragon 8 Gen 3 / SM8650).** Not suitable for the Pad 2 Pro `OPD2413` (`erhai`) or other devices!
> Everything you do is at your own risk. Never flash OTA images or boot-chain partitions (`xbl*`, `tz`, `abl`, `hyp`, `aop`, `uefi`, `devinfo`, `persist`, `modem*`), never use EDL. After installation do not install OxygenOS OTA updates (anti-rollback).

## What is in this repository

| Folder / file | What it contains |
| --- | --- |
| `.github/workflows/` | GitHub Actions build. The main workflow is **`pad2-kali-all`** (builds everything with one click) |
| `scripts/` | Scripts and patches: rootfs tweaks, panel patch, quiet boot logs, module builds, etc. |
| `config/` | `usb-dongles.fragment`, dongle firmware in `config/firmware/`, splash image, Pad 2 Kali settings (`config/kali/`: Miracast, Onboard, polkit, Xfce panel) |
| `tools/` | `prepare-inputs.sh` — helper for the manual input-preparation path |
| `tests/` | Automatic tests (run in CI) |
| `docs/` | Detailed guide (`FULL.ru.md`, `FULL.en.md`) and build details (`BUILD.ru.md`) |
| `LICENSE` | GPL-2.0-only license |

## What you get

- Native Kali Linux on a dedicated `linux` partition; Android (OxygenOS) stays on its own partitions.
- On power-on the **Shelf** menu appears: **Kali** (default) or **Android**, waiting 15 seconds.
- Working: display and touch, Wi-Fi 7 (5 GHz), Bluetooth, audio, sensors, USB-C PD charging, USB Wi-Fi dongles (Realtek 8192EU / 8812AU / 8821AU; the 8821AU combo also has working Bluetooth).
- Miracast to TV: desktop shortcut "Cast to TV (Miracast)" and a panel icon; defaults are the maximum tested quality 1920x1080@30 and 4096 kbit/s. On our TV dongle the picture lags noticeably — that is a dongle limitation, its firmware is left untouched.
- The Xfce desktop is preconfigured like on the tablet: 2x scaling, DPI 110, the old panel with launchers, Kali wallpaper, enlarged theme buttons and `QT_SCALE_FACTOR=2`; the original Smart Keyboard works (the image includes the `libinput` X driver).
- Onboard on-screen keyboard starts minimized in the tray; a guard restarts it after Xfce panel restarts so the tray icon does not disappear.
- Original OnePlus Pad 2 Smart Keyboard (pogo pins + touchpad): keyboard, touchpad pointer, one-finger tap = left click, bottom-right corner tap = right click, two-finger scroll; two/three-finger taps are disabled. Firmware KA026_A_1.5.2 is supported by scripts/patch-pogo-touchpad.py; the synaptics Xorg config is baked into the image.
- Pad 2 settings are baked into `rootfs.img`: 30 % brightness at boot, stable dongle names (`wlanac`, `wlanac2`, `wlanusb`, built-in stays `wlan0`), rtw88 USB2 mode, Wi-Fi powersave off, `us,ru` keyboard layout with Alt+Shift toggle.
- Camera works **directly on the 7.3 kernel (`7.3.0-caihong`)** — no separate 7.4 kernel or ESP required. At CI build time the verified camera stack from `Osilvfe/linux` (`13eb708bbb65`) is ported into 7.3: `camss`/CSIPHY, BPS (`qcom-camera-icp-bps`), ICP (`qcom_camera_icp`) and sensor drivers (`sc820cs`/`sc1320cs`/`gt9772`). Camera modules are packed **inside `initramfs`**, so they load automatically at boot (initramfs mounts tmpfs over `/usr/lib/modules` and copies its own `/lib/modules` there). One **Camera** desktop icon opens live `libcamera 0.7.2+caihong` / GStreamer preview with a front (SC820CS, `1632x1224`) / rear (SC1320CS, `2104x1560`) switch button and a rotation button (**180°** by default). Libcamera is built in CI from public `Osilvfe/libcamera` (`b297636a`); `CAMERA_ICP.mbn` and `bps-striping-*` are downloaded from public `Osilvfe/caihong-linux-rootfs` with SHA-256 verification — no private `camera-stack.tar.gz` is needed and no blobs are committed.
- Default timezone is `Europe/Moscow` (MSK, UTC+3); after boot an Xfce autostart script re-initialises the inherited panel so the screen is not left black.
- Offline time is restored by the userspace RTC offset service: PMK8550 `/dev/rtc0` is read-only (per `docs/SAFETY.md`) and the UTC delta is stored in `/var/lib/caihong-rtc/offset`.

## What you need

- OnePlus Pad 2 `OPD2403` (`caihong`) with an unlocked bootloader.
- A computer with `adb`, `fastboot` and a **USB 2.0** cable/hub (USB 3 can crash ABL in fastboot).
- A GitHub account (free).
- Your own partition/GPT backup and the full OxygenOS OTA of your exact version (follow `conasg/pad2-os/docs/INSTALL.md`, section 2; root ADB on Android is required).

## Step 1. Back up and keep the OTA

While the tablet is in Android, make a full read-only backup following `conasg/pad2-os/docs/INSTALL.md` (section 2: `backup_partitions.sh`, `collect_inventory.sh`). You will get a `pad2-backup/` folder (with `partitions/`, `gpt/`, `inventory/`). Keep it and the full OxygenOS OTA of your version on your computer.

Pack the folder into an archive:

```bash
tar -C /path/to -cf pad2-backup.tar pad2-backup
```

If the file is larger than ~2 GiB, split it into parts below 2 GiB:

```bash
split -b 1900M -d -a 2 pad2-backup.tar pad2-backup.tar.part-
```

## Step 2. Make your private copy

1. On this repository page click **Use this template → Create a new repository**.
2. Enter a name, for example `my-pad2-kali`.
3. Make sure to choose **Private** → **Create repository**.
4. In the copy's settings enable **Actions** (*Settings → Actions → General → Allow all actions and reusable workflows*) and choose **Workflow permissions: Read and write permissions**.

All build files and scripts are already inside the copy — you do not need to download anything separately. **Never upload your backups to a public repository.**

## Step 3. Prepare your files for the build

1. In your private copy create a release: **Releases → Draft a new release**, tag `pad2-artifacts`, then **Publish release**.
2. Upload to that release:
   - `pad2-backup.tar` (or its `pad2-backup.tar.part-*` parts);
   - your **public** SSH key as `ssh-public-key.pub`:
     ```bash
     ssh-keygen -t ed25519 -f ~/.ssh/pad2_kali_ed25519
     # upload ~/.ssh/pad2_kali_ed25519.pub as ssh-public-key.pub
     ```
   - the OTA: either as `OTA.zip.part-*` parts (`split -b 1900M -d -a 2 OTA.zip OTA.zip.part-`), or **do not upload the OTA** — pass a direct link in step 4 (get it with `oplus-ota resolve <link>`; a plain `downloadCheck` link is not suitable — it returns not a file).

> Manual path (optional): `extract-blobs.sh` from `conasg/pad2-os`, then
> `tools/prepare-inputs.sh --upload <pad2-backup> <blobs> ~/.ssh/pad2_kali_ed25519.pub <your-name>/my-pad2-kali`.
> Details are in [docs/BUILD.ru.md](docs/BUILD.ru.md).

## Step 4. Build everything with one click

1. **Actions → `pad2-kali-from-scratch` → Run workflow** → branch `main` → **Run workflow**.
2. Parameters:
   - `ota_url` — paste the direct link to `OTA.zip` if you did not upload the OTA to the release;
   - `ota_md5` — optional MD5 check of OTA.zip after download;
   - `bt_bdaddr` — optional if the address is not in your blobs (`AA:BB:CC:DD:EE:FF`);
   - everything else can stay at default.
3. This workflow runs the whole chain: `pad2-kali-blobs-prepare` (builds `pad2-blobs.tar` and extracts GPT dumps) → `pad2-kali-build` (rootfs, Shelf, GPT) → `pad2-kali-native-esp` (ESP). The first run takes ~1–1.5 hours, later runs are faster (the kernel cache is shared). You can close the tab and come back later.
4. When the green check appears, download the files **with one command** (downloads and verifies sha256):
   ```bash
   bash tools/download-release.sh --repo <your-name>/my-pad2-kali
   ```
   Or manually (verify sha256 against `SHA256SUMS` / `SHA256SUMS.native`):
   - **`rootfs.img`** — split `rootfs.img.zst.part-*` from the `pad2-artifacts` release (reassembled and verified automatically; manually: `cat rootfs.img.zst.part-* > rootfs.img.zst && zstd -d rootfs.img.zst -o rootfs.img`);
   - **`esp-native-dbg.img`** — from the `pad2-artifacts` release (decompress `esp-native-dbg.img.xz`: `xz -d esp-native-dbg.img.xz`);
   - **`pad2-uefi-shelf-avb.img`**, **`sda-gpt-primary-new.img`**, **`sda-gpt-backup-new.img`** — from the `pad2-artifacts` release.

> Step-by-step alternative: first **Actions → `pad2-kali-blobs-prepare`**, then **Actions → `pad2-kali-all`**. A compact click map (in Russian) is in [docs/CLICK-MAP.md](docs/CLICK-MAP.md).

## Step 5. Flash the tablet (short version)

1. Write the new GPT from the UEFI Shelf shell (`telnet 172.16.42.1`) — the exact commands are printed by `gpt-linux.py make` (see [docs/FULL.en.md](docs/FULL.en.md), section "Partition layout").
2. Reboot into fastboot and flash Kali (USB 2.0 cable/hub!):

```bash
fastboot getvar current-slot          # should be a
fastboot flash linux rootfs.img
fastboot flash esp   esp-native-dbg.img
fastboot -w
```

3. Boot Android once — make sure OxygenOS starts.
4. Test and install the Shelf:

```bash
fastboot boot pad2-uefi-shelf-avb.img   # first a test: Kali/Android menu appears and Android boots
fastboot flash boot_a pad2-uefi-shelf-avb.img
```

5. Reboot, choose **Kali** in the Shelf menu. Login `kali`, password `kali` (change it with `passwd`). Grow the partition:

```bash
sudo resize2fs /dev/disk/by-partlabel/linux
```

Check that everything is configured correctly:

```bash
bash tools/post-install-check.sh
```

6. When you boot Android, disable OTA updates:

```bash
adb shell settings put global ota_disable_automatic_update 1
adb shell pm suspend --user 0 com.oplus.romupdate
adb shell am force-stop com.oplus.ota
```

Do not press "Download and install" in the OxygenOS system update app.

## If something goes wrong

- **`release not found` / failed to download from `pad2-artifacts`** — create the `pad2-artifacts` release and upload the files (step 3).
- **`pad2-kali-blobs-prepare`: no `pad2-backup.tar` or OTA** — upload the archive/parts and the OTA (or pass a direct link in `ota_url`).
- **`sha256sum` fails** — rebuild the archive/`pad2-blobs.tar` and upload it again.
- **`ssh-public-key.pub does not look like a public key`** — it must be a `.pub` file (not a private key).
- **`Bluetooth address is missing or has an invalid format`** — pass `bt_bdaddr` when running `pad2-kali-all`.
- **`403` / Actions do not start** — enable Actions and *Workflow permissions: Read and write*.
- **The tablet is not visible in adb/fastboot** — check the USB 2.0 cable/port, `adb devices` / `fastboot devices`.
- **Need to roll everything back** — see the "Rollback" section in [docs/FULL.en.md](docs/FULL.en.md).

## Backing up, keeping a reserve before reinstall, and resetting Kali

Before reinstalling Kali (writing a new `rootfs.img` to the `linux` partition) keep a reserve on your computer/USB stick:
- the old working images: `rootfs.img`, `esp-native-dbg.img`, `pad2-uefi-shelf-avb.img`, GPT dumps (`sda-gpt-primary-new.img`, `sda-gpt-backup-new.img`) and the full partition backup (`pad2-backup/`);
- an archive of your files and custom settings:
  ```bash
  # on the tablet in Kali
  tar -C /home -czf /tmp/kali-home-$(date +%F).tar.gz kali
  sudo tar -C /etc -czf /tmp/kali-etc-$(date +%F).tar.gz X11/xorg.conf.d systemd/system polkit-1/rules.d 2>/dev/null || true
  scp /tmp/kali-home-*.tar.gz /tmp/kali-etc-*.tar.gz <user>@<pc>:/backup/
  ```
  (drop directories that do not exist in `/etc`; the point is to keep your own changes). The helper `sudo bash tools/backup-kali-userdata.sh` creates the same two archives with SHA256SUMS.

- **Resetting Kali to a clean state:** flash a clean `rootfs.img` into the `linux` partition (`fastboot flash linux rootfs.img`) — Android and ESP are not touched; after boot run `sudo resize2fs /dev/disk/by-partlabel/linux`. `fastboot -w` is not needed for a Kali reset (it wipes Android data). If the new image does not suit you, flash the old `rootfs.img` back (and the old ESP if needed). Details are in [docs/FULL.en.md](docs/FULL.en.md).

## Limitations

- Camera runs on kernel 7.3 with the ported 7.4 `camss`/BPS/ICP stack (verified by actual captures on both sensors). When upgrading from an image that used the 7.4 camera kernel, flash the **new `esp-native-dbg.img`** too: camera modules now live inside its `initrd.gz` (initramfs overwrites `/usr/lib/modules` with its bundled set on boot). Never swap `Image.efi`/`initrd.gz`/`pad2.dtb`/`cmdline.utf16` on the ESP individually without regenerating `LINUX.BIN` (SHA-256 manifest of those four files) — Shelf rejects mismatches with `Compromised Data` (`EFI_COMPROMISED_DATA`).
- **Boot splash after the Shelf menu:** Plymouth is disabled and X runs on VT1 (`minimum-vt=1`), with the Kali splash painted on the X root and on the `xfdesktop` window background until wallpaper — the second long black gap before the desktop is gone. One ~2.5–3.5 s black handoff interval before Xorg's first modeset remains (kernel `msm`/dual‑DSI DSC handoff limitation, not fixable from userspace scripts). Do **not** delete `/reserved-memory/splash_region` from `pad2.dtb` — it also holds the `no-map` memory reservation, without which warm reboot fails. The **Camera** app has a single-instance lock (clicking the icon again focuses the existing window instead of opening a competing capture pipeline).
- **Stripes or a white block on the left half of the screen after several warm reboots:** that is stuck internal panel DSC state (with `full_init_on_inherit=0` the panel is never power-cycled). It clears without reflashing or editing files: do a **full power off** (`Shut down` in Shelf or `sudo poweroff`), wait **10–15 s powered off**, then press Power once. Note the UFS disk letter may change between boots (`sda`/`sdb`) — scripts must use the partition label `PAD2ESP` (`/dev/disk/by-label/PAD2ESP`).
- USB-C DisplayPort alt-mode does not work.
- The PMK8550 RTC is read-only; offline time is restored by the `caihong-rtc-offset` userspace service from the saved UTC offset, and synced over NTP when the network is available.
- Sleep is disabled; charging together with a USB dongle requires a USB-C hub with PD.
- Miracast to TV works, but our TV dongle shows noticeable lag; quality settings (720p/1080p, 5 GHz) do not remove it and there is no public dongle firmware — the dongle is not reflashed. Wired USB-C to HDMI/DP (DP alt-mode) does not work yet.
- The `com.oplus.ota` package in OxygenOS 16 cannot be disabled without root; OTA updates are disabled as far as possible — do not start an update manually.

## Detailed documents

- [docs/CLICK-MAP.md](docs/CLICK-MAP.md) — compact "what to click where" map (Russian).
- [docs/FULL.ru.md](docs/FULL.ru.md) — full guide in Russian: layout, installation, ESP, 5 GHz Wi-Fi and dongles, OTA, limitations, rollback, troubleshooting.
- [docs/FULL.en.md](docs/FULL.en.md) — full guide in English.
- [docs/BUILD.ru.md](docs/BUILD.ru.md) — how the build works: workflows, input files, reproducibility (Russian).
- [LICENSE](LICENSE) — GPL-2.0-only. Based on `conasg/pad2-os`, `conasg/pad2-linux`, plus camera drivers from `Osilvfe/linux`, libcamera from `Osilvfe/libcamera` and firmware from `Osilvfe/caihong-linux-rootfs`.
