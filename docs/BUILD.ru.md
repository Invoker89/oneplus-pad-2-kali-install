# Подробности сборки: OnePlus Pad 2 (OPD2403 / caihong) — Kali Linux в GitHub Actions

> Это подробное описание для тех, кому нужны детали. Краткая пошаговая инструкция «для новичка» — в [../README.md](../README.md).

[![CI](https://github.com/Invoker89/oneplus-pad-2-kali-install/actions/workflows/pad2-kali-ci.yml/badge.svg)](https://github.com/Invoker89/oneplus-pad-2-kali-install/actions/workflows/pad2-kali-ci.yml)
[![License: GPL-2.0-only](https://img.shields.io/badge/license-GPL--2.0--only-blue.svg)](../LICENSE)

> **Авторство:** всё портирование и адаптация Kali Linux для OnePlus Pad 2 (исследование, патчи ядра и драйверов, CI‑сборка, отладка и документация) выполнены ИИ‑агентом. Владелец репозитория предоставил устройство для тестов и не присваивает себе авторство портирования.

Публичный набор файлов для сборки нативной Kali Linux (`kali-rolling`, arm64) для OnePlus Pad 2: workflow GitHub Actions, скрипты, патчи ядра/драйверов, конфиг USB‑донглов и прошивки для встроенных драйверов. Здесь **нет** готовых образов и персональных данных — каждый собирает образы из своих собственных (per‑unit) данных в своей **приватной** копии этого репозитория.

> ⚠️ **Только для OnePlus Pad 2 `OPD2403` (`caihong`, Snapdragon 8 Gen 3 / SM8650).** Не подходит для Pad 2 Pro (`OPD2413`, `erhai`) и других устройств.
> Все действия — на ваш риск. Никогда не прошивайте OTA и разделы загрузочной цепочки (`xbl*`, `tz`, `abl`, `hyp`, `aop`, `uefi`, `devinfo`, `persist`, `modem*`), не используйте EDL. После установки не ставьте OTA OxygenOS (anti‑rollback).
> Краткая пошаговая инструкция по установке на планшет — в [README.md](../README.md), полная — в [FULL.ru.md](FULL.ru.md).

---

## Как устроена сборка

```
conasg/pad2-os + conasg/pad2-linux (pinned 7.3)
Osilvfe/linux (GPL-драйверы камеры 7.4, скачиваются по закреплённому SHA с проверкой SHA-256)
Osilvfe/libcamera (исходники libcamera 0.7.2+caihong) + Osilvfe/caihong-linux-rootfs (прошивки ICP/BPS)
        │
        ▼
Invoker89/oneplus-pad-2-kali-install (публичный шаблон) ──► ваша приватная копия
        │
        ├─ pad2-kali-from-scratch (ОДИН запуск для новичка)
        │      ├─ pad2-kali-blobs-prepare: pad2-backup.tar + OTA → pad2-blobs.tar + GPT-дампы
        │      ├─ pad2-kali-build ───────► rootfs.img (наши настройки запечены), Shelf, GPT, UKI, esp-layout.json
        │      └─ pad2-kali-native-esp ──► esp-native-dbg.img.xz (рабочая ESP для меню Shelf)
        │
        └─ pad2-kali-all (если blob’ы уже готовы: build + native-esp)
```

## Что лежит в репозитории

| Путь | Что это |
| --- | --- |
| `.github/workflows/pad2-kali-from-scratch.yml` | **Один клик для новичка:** `blobs-prepare` → `build` → `native-esp` (принимает `ota_url`, `ota_md5`, `bt_bdaddr`) |
| `.github/workflows/pad2-kali-all.yml` | Если `pad2-blobs.tar` уже готов: `pad2-kali-build` → `pad2-kali-native-esp` |
| `.github/workflows/pad2-kali-build.yml` | Сборка: ядро, UEFI Shelf, Kali rootfs (`rootfs.img`), GPT‑план, UKI ESP (также вызывается из `pad2-kali-all`/`from-scratch`) |
| `.github/workflows/pad2-kali-native-esp.yml` | Главная ESP для меню Shelf: ядро с USB‑донглами, патч панели, initramfs, `esp-native-dbg.img.xz` (также вызывается из `pad2-kali-all`/`from-scratch`) |
| `.github/workflows/pad2-kali-blobs-prepare.yml` | Автосборка `pad2-blobs.tar` и GPT‑дампов из ваших `pad2-backup.tar` и OTA (через upstream `extract-blobs.sh`); есть `ota_md5`, `cleanup_inputs` |
| `.github/workflows/pad2-kali-layout.yml` | Опционально: пересборка GPT + макета ESP под другой размер `linux` |
| `.github/workflows/pad2-kali-publish-rootfs.yml` | Опционально: повторная выкладка `rootfs.img.zst` из артефакта частями в релиз (обычно `pad2-kali-build` уже публикует части напрямую) |
| `.github/workflows/pad2-kali-ci.yml` | CI: actionlint, shellcheck/py_compile, тесты и защита от per‑unit файлов |
| `scripts/kali-rootfs-hook.sh` | Создаёт пользователя `kali` и **запекает в rootfs** наши настройки Pad 2 (см. ниже); ассеты для него готовит `scripts/stage-kali-rootfs-assets.sh` |
| `scripts/` | Патчи (`patch-nt36532.py`, `patch-kernel-logs.py`, `patch-debug-init.py`, `patch-pogo-touchpad.py`, `patch-gnome-network-displays.py`), сборка пропатченного Miracast‑бинарника (`build-pad2-miracast.sh`), обёртка `pad2-miracast.sh`, сторож Onboard (`onboard-panel-guard.sh`), сборка модуля панели, `make-pad2-blobs.sh`, `provision-esp-native.sh`, `make-splash.py` и др. |
| `tools/prepare-inputs.sh` | Локальный помощник для ручного пути: проверяет бэкап/blob’ы/SSH‑ключ, пакует `pad2-blobs.tar` и печатает (или с `--upload` выполняет) команды `gh release` |
| `tools/download-release.sh`, `tools/download-release.ps1` | Скачивают файлы из релиза `pad2-artifacts`, сверяют sha256, склеивают `rootfs.img.zst.part-*` в `rootfs.img` и распаковывают `esp-native-dbg.img`; `--run-id`/`-RunId` — только для старых релизов без частей rootfs |
| `tools/post-install-check.sh` | Проверка планшета после установки (яркость, udev, USB2, powersave, раскладка, тачпад, Miracast, Onboard, dmesg, Wi‑Fi/BT) |
| `tools/backup-kali-userdata.sh` | Резерв перед переустановкой: `/home/kali` + выбранные каталоги `/etc` в один каталог с `SHA256SUMS` |
| `tests/` | Офлайн‑тесты (`test-kali-rootfs-hook.sh`, `test-prepare-inputs.sh`), запускаются в CI и не требуют планшета |
| `config/usb-dongles.fragment` | Фрагмент конфига ядра: встроенные драйверы `RTL8XXXU`, `RTW88_8812AU`, `RTW88_8821AU` и др. |
| `config/firmware/` | Generic‑прошивки из Debian `firmware-realtek` для встроенных драйверов донглов (подробности — в `config/firmware/README.md`) |
| `config/splash-bg.png`, `config/kali-logo.png` | Картинка загрузочного splash и логотип |
| `config/kali/` | Ассеты для rootfs: ярлык и панельный launcher Miracast, polkit‑правило NetworkManager, `xfce4-panel.xml` с launcher `2400`, автозапуск/сервис/gschema Onboard |
| `config/bt_bdaddr` | **Не хранится в репозитории** — per‑unit Bluetooth‑адрес передаётся параметром workflow или через ваши приватные данные |

## Что уже запечено в `rootfs.img` (наши настройки Pad 2)

`scripts/kali-rootfs-hook.sh` применяет их автоматически при сборке rootfs, так что после установки всё уже работает:

- **Яркость**: `systemd-backlight` для `ktz8866-backlight` замаскирован, `brightness-init.service` выставляет 30 % (614/2047) при каждой загрузке — чёрного экрана из‑за минимального шага Xfce (409) больше нет;
- **Стабильные имена USB‑донглов**: udev‑правила `70-rtl8xxxu-name.rules` (`wlanusb`) и `70-rtw88-name.rules` (`wlanac`/`wlanac2`); встроенный `ath12k` всегда остаётся `wlan0`;
- **USB2‑режим rtw88**: `/etc/modprobe.d/rtw88-usb-usb2.conf` с `options rtw88_usb switch_usb_mode=0` — Tenda U12/8821AU не срываются в SuperSpeed;
- **Wi‑Fi powersave выключен**: `/etc/NetworkManager/conf.d/20-wifi-powersave-off.conf` (`wifi.powersave = 2`);
- **Русская раскладка**: `/etc/default/keyboard` (`us,ru`, `grp:alt_shift_toggle`) и Xfce‑канал `keyboard-layout` в `~/.config/xfce4/xfconf/xfce-perchannel-xml/keyboard-layout.xml` для пользователя `kali`;
- **Оригинальный тачпад Smart Keyboard** (прошивка `KA026_A_1.5.2`): `/etc/X11/xorg.conf.d/80-oneplus-pogo-touchpad.conf` (synaptics, тап = левый клик, правый нижний угол = правый клик, два пальца = прокрутка, мультитап отключён); ядро/initramfs собираются с `scripts/patch-pogo-touchpad.py`;
- **Внешний вид и ввод X11**: `xserver-xorg-input-libinput` (без него Xorg игнорировал клавиатуру Smart Keyboard), `xinput`, `xserver-xorg-video-fbdev`; старые настройки Xfce из `config/kali/home/` (масштаб 2× `/Gdk/WindowScalingFactor`, `Xft/DPI=110`, панель с ярлыками и Miracast, обои, autostart `caihong-no-blank`/`blueman-applet`/`onboard`, qterminal), `QT_SCALE_FACTOR=2` в `/etc/environment`, кнопки темы `Kali-Dark/xfwm4` увеличены вдвое (оригинал в `Kali-Dark.orig`), polkit-правило `50-nm-wifi-scan-kali.rules`;
- **Miracast**: пропатченный `gnome-network-displays` в `/opt/pad2-miracast/bin/` (собирается в CI из исходников 0.99.0 через `scripts/build-pad2-miracast.sh`), обёртка `/usr/local/bin/pad2-miracast` (`PAD2_WFD_RES=1920x1080@30`, `PAD2_WFD_BITRATE=4096`), polkit‑правило `/etc/polkit-1/rules.d/50-nm-kali.rules`, ярлык на рабочем столе, launcher `2400` на панели Xfce и пакеты Miracast/порталов/GStreamer;
- **Onboard**: автозапуск свёрнутой клавиатуры, gschema‑override (`start-minimized=true`, `show-status-icon=true`), сторож `/usr/local/bin/onboard-panel-guard.sh` и пользовательский сервис `onboard-panel-guard.service` (перезапускает Onboard после перезапуска панели Xfce).

## Что НЕЛЬЗЯ публиковать (только приватная копия)

Эти файлы принадлежат только вашему экземпляру планшета или содержат данные из OTA. Они загружаются в релиз `pad2-artifacts` вашей **приватной** копии репозитория и никогда не коммитятся в публичный GitHub:

- `pad2-blobs.tar`, `pad2-blobs-inputs.tar.xz`, `pad2-backup.tar` — firmware/калибровки/сенсоры вашего экземпляра, `unit/stock-boot.img`, `unit/bt_bdaddr`, `unit/wlan_mac`, `unit/aw_cali.bin`;
- `sda-gpt-primary.img`, `sda-gpt-backup.img` — дампы оригинального GPT вашего планшета;
- `OTA.zip` и его части `OTA.zip.part-*` — полный OTA OxygenOS;
- `stock-boot.img`, `boot_a.img` и любые другие образы разделов;
- приватный SSH‑ключ (в релиз кладётся **только** публичная часть `ssh-public-key.pub`);
- собранные `rootfs.img*`, `esp*.img*`, `pad2-uefi-shelf-avb.img`, `sda-gpt-*-new.img` — они содержат ваши per‑unit данные.

## Требования

- OnePlus Pad 2 `OPD2403` (`caihong`) с разблокированным загрузчиком.
- Аккаунт GitHub (public‑репозитории с GitHub Actions бесплатны; приватная копия использует ваши лимиты Actions — первый запуск сборки ядра занимает ~45–50 минут, обычно этого хватает).
- Компьютер с `adb`, `fastboot`, `gh` (GitHub CLI) по желанию и USB‑2.0 кабелем/хабом для прошивки.
- Ваши per‑unit данные (см. следующий раздел).

---

## Шаг 1. Сделайте приватную копию репозитория

Публичный репозиторий — только источник файлов сборки. Работать нужно в **своей приватной копии**, потому что туда вы загрузите свои бэкапы и blob’ы.

**Через браузер (проще всего):**

1. Откройте страницу этого репозитория и нажмите **Use this template → Create a new repository**.
2. В поле имени укажите, например, `my-pad2-kali`.
3. Выберите **Private** и нажмите **Create repository**.
4. Убедитесь, что во вкладке **Actions** workflow видны (если нет — включите Actions: *Settings → Actions → General → Allow all actions and reusable workflows*), и в *Settings → Actions → General → Workflow permissions* выберите **Read and write permissions** — иначе workflow не сможет создать релиз и загрузить в него файлы.

**Через терминал:**

```bash
gh repo clone Invoker89/oneplus-pad-2-kali-install my-pad2-kali
cd my-pad2-kali
git remote remove origin
gh repo create <ваш-ник>/my-pad2-kali --private --source=. --remote=origin --push
```

## Шаг 2. Подготовьте свои per‑unit данные (один раз)

Нужные файлы берутся **только с вашего планшета** и из OTA ровно вашей версии OxygenOS. Полная процедура бэкапа и инвентаризации описана в upstream‑репозитории `conasg/pad2-os`, файл `docs/INSTALL.md`, раздел **2. Full Read‑Only Device Backup & Blob Extraction**:

```bash
# 1) Резервная копия разделов и GPT (на компьютере; нужен root ADB на планшете с Android)
bash scripts/extract/backup_partitions.sh /path/to/pad2-backup

# 2) Инвентаризация железа/прошивок (на компьютере; нужен root ADB, планшет в Android)
bash scripts/extract/collect_inventory.sh /path/to/pad2-backup/inventory
```

После этого у вас есть папка `pad2-backup/` (в ней `partitions/`, `gpt/sda-gpt-primary.img`, `gpt/sda-gpt-backup.img`, `inventory/`), а также скачанный **полный OTA OxygenOS** ровно вашей версии (например, `OTA.zip`).

### Быстрый путь (рекомендуется): всё соберёт workflow

1. Соберите архив бэкапа и (при необходимости) разбейте большие файлы на части до 2 ГиБ (ограничение GitHub на один ассет релиза):

   ```bash
   tar -C /path/to -cf pad2-backup.tar pad2-backup
   # если pad2-backup.tar больше ~2 ГиБ:
   split -b 1900M -d -a 2 pad2-backup.tar pad2-backup.tar.part-
   # OTA.zip почти всегда больше 2 ГиБ — режем на части:
   split -b 1900M -d -a 2 OTA.zip OTA.zip.part-
   ```

2. Создайте релиз `pad2-artifacts` в вашей приватной копии (см. шаг 3) и загрузите туда `pad2-backup.tar` (или `pad2-backup.tar.part-*`) и `OTA.zip.part-*` (или укажите прямую ссылку на OTA в параметре `ota_url` при запуске workflow).
3. Запустите workflow **`pad2-kali-blobs-prepare`** (параметры: `skip_sensors=false`, `wlan_mac` — по желанию, `ota_url` — если OTA не загружен в релиз, `publish_release=true`). Он сам:
   - проверит `SHA256SUMS` вашего бэкапа;
   - прогонит upstream `extract-blobs.sh` с вашим `pad2-backup` и OTA;
   - упакует `pad2-blobs.tar`, `pad2-blobs.tar.sha256` и `pad2-blobs-files.sha256`;
   - извлечёт `sda-gpt-primary.img` и `sda-gpt-backup.img` из вашего бэкапа;
   - положит всё это в релиз `pad2-artifacts` и в артефакт `pad2-blobs-<run_id>`.

4. Останется добавить в релиз `pad2-artifacts` свой **публичный** SSH‑ключ `ssh-public-key.pub` (см. ниже) — и можно запускать сборку.

> Если OTA и бэкап уже разложены локально и вы предпочитаете ручной путь: выполните
> `bash scripts/extract/extract-blobs.sh --backup /path/to/pad2-backup --ota /path/to/OTA.zip` (нужен Linux/Docker с arm64, либо запустите его на ARM64‑раннере), затем
> `tools/prepare-inputs.sh --upload /path/to/pad2-backup /path/to/blobs ~/.ssh/pad2_kali_ed25519.pub <ваш-ник>/my-pad2-kali`.
> Скрипт проверит файлы, соберёт `pad2-blobs.tar` + `.sha256` и загрузит `pad2-blobs.tar`, `.sha256`, GPT‑дампы и `ssh-public-key.pub` в релиз `pad2-artifacts`. Без `--upload` он просто напечатает готовые команды `gh release upload`.

### Ваш SSH‑публичный ключ

Создайте новую пару ключей, если её ещё нет:

```bash
ssh-keygen -t ed25519 -f ~/.ssh/pad2_kali_ed25519
```

В релиз кладётся **только** файл `~/.ssh/pad2_kali_ed25519.pub` под именем `ssh-public-key.pub`. **Приватный ключ никуда не загружайте.** Workflow `pad2-kali-build` проверяет формат ключа (`ssh-keygen -l`) и остановится с понятной ошибкой, если файл не похож на `.pub`.

### Bluetooth‑адрес встроенного контроллера

Он нужен workflow `pad2-kali-native-esp` для патча DTB. Workflow проверяет его **в самом начале** (до долгой сборки ядра) и ищет в таком порядке: параметр запуска `bt_bdaddr` → локальный `config/bt_bdaddr` (не коммитится) → `unit/bt_bdaddr` внутри `pad2-blobs.tar`. Формат: `AA:BB:CC:DD:EE:FF`. Если `unit/bt_bdaddr` в вашем архиве отсутствует, просто укажите адрес при запуске workflow (его можно посмотреть в Android: *Настройки → О планшете* или в вашем `inventory/system/getprop.txt` по ключу `persist.vendor.service.bdroid.bdaddr`).

## Шаг 3. Создайте релиз `pad2-artifacts` и загрузите входные файлы

**Релиз `pad2-artifacts` нужен для ваших приватных файлов.** Workflow сами создают его при публикации результатов, если его ещё нет, но для первого запуска `pad2-kali-blobs-prepare` релиз нужно создать вручную:

1. В вашей **приватной** копии репозитория откройте **Releases → Draft a new release**.
2. В поле **Choose a tag** введите `pad2-artifacts` (нажмите «Create new tag»), название и описание — любые, нажмите **Publish release**.
3. Прикрепите файлы (drag & drop в браузере или командой `gh`):

   - **быстрый путь** (сначала только сырьё для `pad2-kali-blobs-prepare`):
     ```bash
     gh release upload pad2-artifacts \
       pad2-backup.tar OTA.zip.part-* \
       --repo <ваш-ник>/my-pad2-kali
     ```
     (если `pad2-backup.tar` разбит — вместо него `pad2-backup.tar.part-*`; OTA можно не загружать, а передать `ota_url` при запуске workflow; позже добавьте `ssh-public-key.pub`)
   - **ручной путь** (`tools/prepare-inputs.sh --upload` уже загрузил `pad2-blobs.tar`, `.sha256`, GPT‑дампы и `ssh-public-key.pub`).

После `pad2-kali-blobs-prepare` (или ручного пути) в релизе должны быть пять обязательных файлов для `pad2-kali-build`:
`pad2-blobs.tar`, `pad2-blobs.tar.sha256`, `sda-gpt-primary.img`, `sda-gpt-backup.img`, `ssh-public-key.pub`.

> Workflow `pad2-kali-build` и `pad2-kali-native-esp` проверяют входы сразу и выдают понятные ошибки: нет релиза/файла, пустой файл, неверная sha256, битый `esp-layout.json`, неправильный формат SSH‑ключа или `bt_bdaddr`. После `pad2-kali-build` в релизе появится `esp-layout.json`, нужный для `pad2-kali-native-esp`.

## Шаг 4. Запустите сборку

Все workflow запускаются вручную: вкладка **Actions → выбрать workflow → Run workflow → ветка `main` → Run workflow**.

**Рекомендуется для первого запуска — `pad2-kali-from-scratch`:** достаточно загрузить в релиз `pad2-backup.tar` (или части), `ssh-public-key.pub` и указать OTA (файлом/частями или прямой ссылкой `ota_url`), затем один раз нажать **Run workflow**. Он выполнит `pad2-kali-blobs-prepare` → `pad2-kali-build` → `pad2-kali-native-esp`. Параметры: `ota_url`, `ota_md5` (необязательно), `bt_bdaddr`, `kali_packages`, `kali_gib`, `kali_rootfs_size`, `kali_mirror`, `cleanup_inputs` (удалить входные `pad2-backup.tar*`/`OTA.zip*` после успеха). Когда workflow завершится, в релизе `pad2-artifacts` будут все итоговые файлы, а в артефактах — `rootfs.img.zst`.

Если `pad2-blobs.tar` уже готов, можно запустить **`pad2-kali-all`** (то же самое без `blobs-prepare`). Отдельные workflow ниже нужны, если вы хотите пересобрать/запустить только часть (например, только ESP после изменения `bt_bdaddr` или после `pad2-kali-layout`).

Скачать готовые файлы и проверить sha256 можно одной командой:

```bash
bash tools/download-release.sh --repo <ваш-ник>/my-pad2-kali --run-id <run_id>
# PowerShell: .\tools\download-release.ps1 -Repo <ваш-ник>/my-pad2-kali -RunId <run_id>
```

На планшете после установки запустите `bash tools/post-install-check.sh` (под `sudo`, чтобы прочитать dmesg).

### 4.1. `pad2-kali-build` — rootfs, Shelf, GPT и UKI (шаг 1 из `pad2-kali-all`)

Параметры запуска (можно оставить значения по умолчанию):

| Параметр | По умолчанию | Смысл |
| --- | --- | --- |
| `kali_packages` | `kali-linux-default,kali-desktop-xfce,xfce4-xkb-plugin,xserver-xorg-input-synaptics,onboard,x11-utils,gnome-network-displays,dnsmasq-base,nftables,iptables,avahi-daemon,xdg-desktop-portal,xdg-desktop-portal-gtk,xdg-desktop-portal-xapp,gstreamer1.0-plugins-good,gstreamer1.0-plugins-bad,gstreamer1.0-plugins-ugly,gstreamer1.0-libav,gstreamer1.0-tools,gstreamer1.0-pipewire,xserver-xorg-input-libinput,xserver-xorg-video-fbdev,xinput,imagemagick,gir1.2-gstreamer-1.0,gir1.2-gst-plugins-base-1.0,gstreamer1.0-gtk3` | Пакеты Kali (базовые pad2‑os компоненты добавляются автоматически) |
| `kali_gib` | `180` | Планируемый размер раздела `linux` в ГиБ (меняет будущий GPT, сам планшет не трогает) |
| `kali_rootfs_size` | `16G` | Размер файла `rootfs.img` (на первом запуске Kali расширяется до всего раздела `linux`) |
| `build_camera` | `false` | Устаревший параметр upstream-камеры pad2-os; камера ставится автоматически на этапе сборки ядра и rootfs (см. ниже) |
| `publish_release` | `true` | Положить результаты в релиз `pad2-artifacts` вашей приватной копии |
| `kali_mirror` | `https://kali.download/kali` | Зеркало или снимок Kali (URL); можно указать свой snapshot‑репозиторий |

Перед сборкой rootfs workflow отдельным шагом собирает пропатченный `gnome-network-displays` в контейнере `kalilinux/kali-rolling` (`scripts/build-pad2-miracast.sh`), а `scripts/stage-kali-rootfs-assets.sh` раскладывает хук и ассеты в `pad2-os`. Затем проверяется, что в `rootfs.img` действительно лежат конфиг тачпада, Miracast‑бинарник/обёртка/polkit‑правило и файлы Onboard.

Камера работает на ядре 7.3, ядро 7.4 и приватный `camera-stack.tar.gz` больше не требуются:
- **Загрузочная заставка после меню Shelf** (`scripts/kali-rootfs-hook.sh`, `scripts/caihong-splash-fb.sh`, `config/kali/caihong-splash.service`, `scripts/x-boot-splash.py`, `scripts/caihong-x-watch.py`):
  - `caihong-splash.service` стартует рано в `sysinit.target` (без искусственного `sleep 2` и без блокировки запуска LightDM): рисует `splash.raw` в буфер `msmdrmfb` через стандартный fbdev, ставит яркость 30 % и отключается от перерисовки буфера, как только X-сервер создаёт сокет `/tmp/.X11-unix/X0`.
  - Plymouth и вспомогательные снимки экрана при загрузке (`plymouth-start`, `caihong-plymouth`, `caihong-boot-snapshots`, `fb-keepopen` и др.) маскируются в `/etc/systemd/system` ссылками на `/dev/null` — они добавляли только остановку Plymouth перед X (~1,3 с) и чёрные вспышки от `xwd`.
  - В LightDM задаётся `minimum-vt=1` в секции **`[LightDM]`** (в `[Seat:*]` LightDM игнорирует этот ключ как неизвестный и уводит X на неактивную VT7) — X стартует сразу на VT1 без переключения консоли.
  - `display-setup-script=/usr/local/sbin/x-boot-splash` (~0,1–0,2 с, всегда завершается с кодом 0) рисует заставку как фон корневого окна X из предварительно подготовленного hook-ом `root-splash-3000x2120.bgrx` (тот же `splash.raw`) и запускает пассивный помощник `caihong-x-watch.py` (без захвата WM, только `SubstructureNotifyMask` и безопасный обработчик X-ошибок), который ставит окну `xfdesktop` нашу картинку как `background_pixmap`. Благодаря этому пропадает многосекундный чёрный экран перед обоями, а обои дополнительно предзагружаются в кэш страниц ещё во время ранней заставки.
  - Что остаётся честно: пока `msm` занимает дисплей и до первого полного modeset-а Xorg проходит один чёрный интервал (около 2,5–3,5 с реального времени — по замерам на видео 240 fps буфер `msmdrmfb` в этом окне на панели физически не сканируется). Экспериментальное удаление `/reserved-memory/splash_region` из DTB на этой модели не применять: он также держит `no-map` резервирование `0xd5100000`, без которого тёплая перезагрузка падает.
  - **Если после серии тёплых перезагрузок на панели появились полосы/белый прямоугольник на левой половине** (внутреннее DSC‑состояние панели при `full_init_on_inherit=0` переживает тёплый ребут): сделать полный `poweroff`, подождать 10–15 с в выключенном состоянии и включить кнопкой Power — панель физически разряжается и приходит в исходное состояние без правок файлов.
  - **Архив эталонного рабочего ядра #7 для разбора/доработок (для мейнтейнеров):** в приватном релизе `pad2-artifacts` приватного репозитория CI (`Invoker89/pad2-kali-build-private`) опубликованы: `kernel-7.3-caihong-kernel7-Image` (побайтово оригинальный бинарь `Image` #7, sha256 `5fba0a0b3c39838d3c90b857dcd19011e947f74bb9fc3f6fbabd188887fb4a86`), `kernel-7.3-caihong-kernel7-sources.tar.xz` (проверенное наложение 54 изменённых/добавленных исходных файлов поверх чистого `conasg/pad2-linux` `cba0424cfb73` + точный `.config`) и `kernel-7.3-caihong-kernel7-symbols.tar.xz` (`vmlinux` со 447 тыс. символов + `System.map` + парный `Image` той же пересборки — для поиска имён функций). Публичные сборки при этом собирают то же ядро сами из исходников (`patch-camera-73.py`, 54 файла с проверкой SHA‑256, плюс `.config` из `config/camera-7.3.fragment`).
- **Автопроверка компиляции ядра и libcamera (`pad2-kali-compile-check.yml`):** отдельный лёгкий workflow `pad2-kali-compile-check` собирает на раннере `ubuntu-24.04-arm` полное ядро (`Image`, DTB, `modroot` со всеми 5 камерными `.ko` модулями) и `libcamera` из публичных источников — **без приватных блобов устройства, SSH-ключей и Bluetooth-адреса** и **без публикации в Releases** (отчёт с размерами и SHA-256 выводится только в `Step Summary` запуска). Проверяет сигнатуры ARM64 `Image` и FDT, камерные флаги `.config`, `vermagic` модулей против `kernelrelease`, архитектуру `AArch64` ELF библиотек libcamera и отсутствие `not found` в `ldd`. Запускается вручную из вкладки Actions (`pad2-kali-compile-check` → `Run workflow`) и автоматически на Pull Request, меняющих скрипты ядра/камеры (поэтому обычный push в `main` его не запускает).
- Перед сборкой ядра оба workflow (`pad2-kali-build` и `pad2-kali-native-esp`) добавляют `config/camera-7.3.fragment` к `caihong_defconfig` и запускают `scripts/patch-camera-73.py pad2-linux`. Скрипт скачивает GPL-исходники драйверов камеры из публичного `Osilvfe/linux` (закреплённый коммит `13eb708bbb65`, SHA-256 каждого из 54 файлов (включая заголовок `include/linux/remoteproc/qcom_camera_icp.h`, который в базовом 7.3 имеет другой ABI и обязательно заменяется версией из Osilvfe) встроен в скрипт и проверяется), переносит их в 7.3, адаптирует API (`v4l2_subdev_client_info`, `devm_k*` типизированные аллокации, `phy_get_by_of_node`, scoped endpoint iterator, `GENERIC_PHY_MIPI_DPHY`), включает SCL stretching в `i2c-qcom-cci` и обновляет эндпоинты сенсоров/убирает `dma-coherent` у узла `&camss` в `sm8650-oneplus-caihong.dts`. Эти файлы включены в ключ кэша ядра `caihong-kernel-v8-...` (при первой сборке после обновления ядро пересоберётся один раз). Модули камер собираются как `=m` и через `modroot` попадают внутрь `initramfs` (`build-initramfs.sh` с `MODTREE`) — поэтому в системе они загружаются автоматически.
- В `pad2-kali-build` libcamera `0.7.2+caihong` и её GStreamer-плагин собираются из публичного исходника `Osilvfe/libcamera` (`scripts/build-libcamera-caihong.sh`, коммит `b297636af143`) в `/opt/caihong-camera-test/camera/...`, а прошивки `CAMERA_ICP.mbn` и все 5 `bps-striping-*.bin` скачиваются из публичного `Osilvfe/caihong-linux-rootfs` с проверкой SHA-256 (`scripts/fetch-camera-firmware.sh`) и копируются в `/usr/lib/firmware/qcom/sm8650/` rootfs. `kernel-compat.sh` на 7.3 намеренно не перезаписывает прошивки (прошивка ICP из OTA несовместима с рабочей BPS-конфигурацией).
- Все правки ESP (`ramoops`, Bluetooth‑адрес, splash) и пересчёты `LINUX.BIN` в `native-esp` выполняются CI автоматически после правок DTB/initrd. Ручная замена файлов на ESP требует пересчёта `LINUX.BIN` (манифест размеров и SHA-256 четырёх файлов `EFI/PAD2/LINUX/`, CRC32).

Первый запуск занимает **~1–1,5 часа** (ядро ~45–50 минут, потом rootfs и упаковка), повторные — быстрее благодаря кэшу ядра. После успешного завершения:

- **артефакт workflow** `pad2-kali-arm64-<run_id>`: внутри `pad2-os/out/rootfs/rootfs.img.zst` (это будущий `rootfs.img`), а также `Image`, UKI, GPT‑образы, `esp.img` и `SHA256SUMS`;
- **релиз `pad2-artifacts`**: `pad2-uefi-shelf-avb.img` (UEFI Shelf), `esp.img`, `pad2-kali-<...>.efi` (UKI), `sda-gpt-primary-new.img`, `sda-gpt-backup-new.img`, `esp-layout.json`, `SHA256SUMS`.

> `esp.img` из этого шага — UKI‑вариант; для рабочего меню Shelf с нативным Linux используйте ESP из шага 4.2 (`esp-native-dbg.img.xz`). `esp-layout.json` из релиза нужен для шага 4.2.

### 4.2. `pad2-kali-native-esp` — native ESP для Shelf (шаг 2 из `pad2-kali-all`)

Параметры запуска:

| Параметр | Обязателен | Смысл |
| --- | --- | --- |
| `bt_bdaddr` | нет | Ваш Bluetooth‑адрес (`AA:BB:CC:DD:EE:FF`). Если пусто — берётся из `config/bt_bdaddr` (локально) или `unit/bt_bdaddr` в `pad2-blobs.tar`. Проверяется в начале workflow (до сборки ядра); если адреса нет или формат неверный — workflow сразу остановится с понятной ошибкой |

Этот workflow скачивает из релиза `pad2-artifacts` ваш `pad2-blobs.tar`, `.sha256` и `esp-layout.json`, собирает ядро с USB‑донглами и патчами (первый раз ~45–50 минут, потом кэш), пересобирает модуль панели, собирает initramfs со встроенными прошивками донглов, splash, патчит DTB (ramoops и Bluetooth‑адрес) и публикует в релиз:

- `esp-native-dbg.img.xz` — сжатый образ ESP (это тот самый образ для раздела `esp`);
- `SHA256SUMS.native` — контрольные суммы.

Скачать файлы из релиза:

```bash
gh release download pad2-artifacts --repo <ваш-ник>/my-pad2-kali \
  --pattern 'esp-native-dbg.img.xz' --pattern 'SHA256SUMS.native' --dir out
xz -d out/esp-native-dbg.img.xz        # получится out/esp-native-dbg.img
```

Проверьте sha256 по `SHA256SUMS.native` перед прошивкой.

### 4.3. Опционально: `pad2-kali-layout`

Если вы хотите изменить размер `linux` (`kali_gib`) или ESP (`esp_mib`), не пересобирая всё: запустите `pad2-kali-layout` с нужными значениями. Он пересоберёт `sda-gpt-*-new.img` и `esp-layout.json` (и UKI‑`esp.img`) в релизе. После этого **обязательно перезапустите `pad2-kali-native-esp`**, чтобы нативная ESP была собрана под новый `esp-layout.json`.

### 4.4. Опционально: `pad2-kali-publish-rootfs`

Чтобы скачать `rootfs.img.zst` не из артефактов, а из релиза: запустите `pad2-kali-publish-rootfs`, указав `run_id` успешного запуска `pad2-kali-build`. Он разобьёт `rootfs.img.zst` на части `< 2 ГиБ` и положит их в релиз с файлом со списком частей и sha256; склеиваются команды `cat rootfs.img.zst.part-* > rootfs.img.zst`.

## Шаг 5. Скачайте итоговые файлы и установите

Итоговый комплект для установки (все sha256 сверяйте с `SHA256SUMS` / `SHA256SUMS.native`):

| Файл | Откуда | Куда |
| --- | --- | --- |
| `rootfs.img` | артефакт `pad2-kali-build`: `rootfs.img.zst` → `zstd -d rootfs.img.zst -o rootfs.img` | `fastboot flash linux rootfs.img` |
| `esp-native-dbg.img` | релиз `pad2-artifacts`: `esp-native-dbg.img.xz` → `xz -d` | `fastboot flash esp esp-native-dbg.img` (или `dd` из Kali при обновлении) |
| `pad2-uefi-shelf-avb.img` | релиз `pad2-artifacts` | сначала `fastboot boot`, после проверки — `fastboot flash boot_a` |
| `sda-gpt-primary-new.img`, `sda-gpt-backup-new.img` | релиз `pad2-artifacts` | запись GPT из shell Shelf по инструкции |

Полный порядок установки, разметки, отката, отключения OTA и настройки — в **[../README.md](../README.md)**. Ничего не прошивайте, пока не прочитаете её целиком.

## Частые проблемы

- **`release not found` / workflow не может скачать `pad2-artifacts`** — в вашей приватной копии не создан релиз с тегом `pad2-artifacts` или в нём нет нужных входных файлов (см. шаг 3).
- **`pad2-kali-blobs-prepare`: не найден `pad2-backup.tar` или `OTA.zip`** — загрузите архив `pad2-backup.tar` (или его части `.part-*`) и OTA (частями `OTA.zip.part-*` либо укажите `ota_url` — именно прямую ссылку на zip, например из `oplus-ota resolve <ссылка>`; `downloadCheck`-ссылка отдаёт JSON, а не файл) в релиз `pad2-artifacts`; части склеиваются автоматически.
- **`MD5 OTA не совпадает`** — проверьте `ota_md5` (ожидается MD5 файла OTA.zip) или перекачайте OTA.
- **`Bluetooth-адрес не задан или неверного формата`** — укажите `bt_bdaddr` при запуске `pad2-kali-native-esp` или добавьте `unit/bt_bdaddr` в `pad2-blobs.tar`.
- **`ERROR: sha256 pad2-blobs.tar не совпадает...`** — пересоберите `pad2-blobs.tar` (workflow `pad2-kali-blobs-prepare` или `tools/prepare-inputs.sh --upload`), чтобы `.sha256` соответствовал архиву.
- **Workflow `pad2-kali-build` долго идёт на первом запуске** — это нормально: собирается ядро (~45–50 минут) и rootfs. Повторные запуски используют кэш.
- **Не запускаются Actions или ошибка `403`/`Resource not accessible` при создании релиза** — включите Actions и в *Settings → Actions → General → Workflow permissions* вашей приватной копии выберите **Read and write permissions**.
- **Публичный репозиторий и приватность** — не делайте свою копию публичной после загрузки per‑unit файлов и не прикладывайте свои `pad2-blobs.tar`, GPT‑дампы и OTA ни к issue, ни к релизам публичных репозиториев.

## Воспроизводимость

- Все workflow закреплены на одном проверенном коммите `conasg/pad2-os` — `a708a8d14ac324f2520cc2a8421ded1690f2dea0`; ядро берётся из pinned‑коммита в `pad2-os/kernel.lock`.
- `pad2-kali-build` и `pad2-kali-all` принимают параметр `kali_mirror` (по умолчанию `https://kali.download/kali`): можно указать зеркало или снимок Kali. Официальный `snapshot.kali.org` на момент проверки не резолвится (нет A/AAAA‑записи), поэтому по умолчанию используется `kali.download`; если у вас есть доступный снимок Kali — подставьте его URL.
- Ключ кэша ядра общий у `pad2-kali-build` и `pad2-kali-native-esp` (`caihong-kernel-v7-…`, включает `kernel.lock`, `build-kernel.sh`, `config/usb-dongles.fragment`, `scripts/patch-kernel-logs.py` и `scripts/patch-pogo-touchpad.py`) — ядро собирается один раз, а не дважды.
- Исходник пропатченного `gnome-network-displays` (0.99.0) скачивается в `scripts/build-pad2-miracast.sh` с зеркала Kali и проверяется по sha256; сам бинарник — артефакт сборки и в публичный репозиторий не коммитится.
- UEFI Shelf кэшируется отдельно (`caihong-uefi-shelf-…`, ~6–7 минут экономии на повторных запусках).
- Для полной побайтовой воспроизводимости `rootfs.img` также нужен доступ к снимку пакетов `kali-rolling` и фиксированный digest базового образа `kalilinux/kali-rolling`.

## Проверки (CI)

Workflow **`pad2-kali-ci`** (`.github/workflows/pad2-kali-ci.yml`) запускается на push/PR и вручную на `ubuntu-latest` и не использует per‑unit данные:

- `actionlint` для всех workflow;
- `bash -n` + `shellcheck -S error` для `scripts/*.sh`, `tools/*.sh`, `tests/*.sh`;
- `python3 -m py_compile` для `scripts/*.py`;
- офлайн‑тесты `tests/test-kali-rootfs-hook.sh` (проверяет все запекаемые файлы/симлинки) и `tests/test-prepare-inputs.sh`;
- guard против per‑unit файлов в публичном репозитории (`config/bt_bdaddr`, `*.img`, `*.tar*`, `*.zip`, `pad2-blobs*` и т.п.);
- GitHub Actions закреплены по commit SHA (checkout / cache / upload-artifact).

## English summary

Public build kit for native Kali Linux (`kali-rolling`, arm64) on OnePlus Pad 2 (`OPD2403` / `caihong`). It contains GitHub Actions workflows, kernel/driver patches, USB dongle kernel config and generic Realtek firmware. No per-unit artifacts are published: click **Use this template** to create your own **private** copy, upload your own backup/OTA to a private `pad2-artifacts` release, run `pad2-kali-blobs-prepare`, then `pad2-kali-all`. Full installation guide: https://github.com/Invoker89/oneplus-pad-2-kali-install. Porting and adaptation were performed by an AI agent.

## Лицензия и благодарности

Код в репозитории распространяется под **GPL‑2.0-only** (полный текст — в файле [`../LICENSE`](../LICENSE)), если в файле не указано иное. Проект основан на открытых наработках **[conasg/pad2-os](https://github.com/conasg/pad2-os)** и **[conasg/pad2-linux](https://github.com/conasg/pad2-linux)**; прошивки в `config/firmware/` — generic‑файлы из Debian‑пакета `firmware-realtek` (см. `config/firmware/README.md`). Проект не связан с OnePlus, OPPO или Qualcomm.
