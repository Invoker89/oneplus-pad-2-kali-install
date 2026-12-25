# Установка Kali Linux на планшет OnePlus Pad 2

> **Авторство:** всё портирование и адаптация Kali Linux для OnePlus Pad 2 (исследование, патчи ядра и драйверов, CI‑сборка, отладка и документация) выполнены ИИ‑агентом. Владелец репозитория предоставил устройство для тестов и не присваивает себе авторство портирования.

Пошаговая инструкция по установке нативной Kali Linux (`kali-rolling`, arm64) на OnePlus Pad 2 (OPD2403, кодовое имя `caihong`, Snapdragon 8 Gen 3 / SM8650) с сохранением Android (OxygenOS) и выбором ОС при загрузке.

**English version:** [FULL.en.md](FULL.en.md)

> **Только для OPD2403 (`caihong`).** Не подходит для OnePlus Pad 2 Pro (`OPD2413`, `erhai`) и других устройств.
> Все действия — на ваш риск. Никогда не прошивайте OTA/образы загрузочной цепочки (`xbl*`, `tz`, `abl`, `hyp`, `aop`, `uefi`, `devinfo`, `persist`, `modem*`) и не используйте EDL: возможен необратимый откат/окирпичивание.

## Один репозиторий

Здесь лежит всё сразу: `.github/workflows/` (сборка в GitHub Actions), `scripts/`, `config/` (конфиг донглов и прошивки), `tools/`, `tests/` и эта инструкция. Готовых образов и персональных данных в репозитории нет: каждый собирает образы из своих per‑unit данных в приватной копии.

## Что получится

- Kali Linux работает нативно (без proot/termux) на отдельном разделе `linux` (ext4, метка `caihong-root`), со своим ядром и initramfs на отдельном разделе `esp` (FAT32, 512 МиБ). Используется ядро `7.3.0-caihong` из `pad2-linux` с портированным в CI камерным стеком от `Osilvfe/linux` (`13eb708bbb65`) — ядро 7.4 и его ESP больше не требуются.
- Android остаётся на своих разделах (`boot_b`, `userdata` и т.д.) без изменений.
- При загрузке показывается меню UEFI Shelf (`boot_a`): **Kali** (по умолчанию) или **Android**. Меню ждёт 15 секунд.
- В Kali работают: дисплей и тач, встроенный Wi‑Fi 7 (ath12k, 5 ГГц), Bluetooth, звук, датчики, зарядка через USB‑C (PD), USB‑донглы Wi‑Fi (Realtek 8192EU/8812AU/8821AU; у 8821AU работает и Bluetooth‑часть) через встроенные драйверы ядра.
- **Камера:** один значок **Camera** на рабочем столе открывает живое превью через libcamera/GStreamer с кнопкой переключения фронтальной (SC820CS, `1632×1224`) и задней (SC1320CS, `2104×1560`) камер и кнопкой поворота (по умолчанию **180°** для обеих камер). Стек: ядро **7.3.0-caihong** с перенесённым в CI камерным стеком (`camss` встроен в ядро, `qcom_camera_icp`/`qcom-camera-icp-bps`, сенсоры `sc820cs`/`sc1320cs`/`gt9772` — модулями), `libcamera 0.7.2+caihong` (собирается CI из публичного `Osilvfe/libcamera`, коммит `b297636af143`), прошивка `CAMERA_ICP.mbn` и все 5 таблиц `bps-striping-*` (скачиваются CI из публичного `Osilvfe/caihong-linux-rootfs` с проверкой SHA-256 и кладутся в `/usr/lib/firmware/qcom/sm8650/`). Приватный `camera-stack.tar.gz` не обязателен. Проверенные режимы съёмки на железе: фронт `1632×1224` и `3264×2448`, задняя `2104×1560` и `4208×3120` (NV12 через аппаратный BPS).
- Настройки Pad 2 уже запечены в `rootfs.img` при сборке (`scripts/kali-rootfs-hook.sh`): яркость 30 % при загрузке, стабильные имена USB‑донглов (`wlanac`/`wlanac2`/`wlanusb`, встроенный — `wlan0`), USB2‑режим rtw88 (`switch_usb_mode=0`), выключенный Wi‑Fi powersave, раскладка `us,ru` с переключением Alt+Shift, часовой пояс `Europe/Moscow` (MSK, UTC+3), приложение `Camera` и авто-переинициализация панели после входа в Xfce.
- Время offline восстанавливается userspace‑сервисом `caihong-rtc-offset` по сохранённому UTC‑смещению; PMK8550 `/dev/rtc0` читается только на чтение.
- Спящий режим отключён; зарядка возможна через USB‑C хаб с PD.

## Требования

- OnePlus Pad 2 `OPD2403` (`caihong`), OxygenOS с уже разблокированным загрузчиком (fastboot).
- Компьютер с USB‑2.0 кабелем/хабом (USB 3 в fastboot может ронять ABL), `fastboot`, `adb`, `python3`.
- Оригинальный полный бэкап разделов и OTA ровно вашей версии OxygenOS — для откатов и извлечения собственных (per‑unit) бинарников.
- Аккаунт GitHub и приватная копия этого репозитория (**Use this template → Private**): сборка ядра/rootfs/ESP идёт в GitHub Actions (ARM64‑раннеры), локальная кросс‑сборка не требуется.
- Запас времени (~1 час) и стабильное питание.

## Чеклист первых шагов

- [ ] Убедиться, что устройство — **OnePlus Pad 2 `OPD2403` (`caihong`)**, а не Pad 2 Pro `OPD2413`.
- [ ] Сделать и проверить полный бэкап разделов/GPT и сохранить OTA OxygenOS ровно своей версии.
- [ ] Разблокировать загрузчик (если ещё не) и получить root ADB для бэкапа по `conasg/pad2-os/docs/INSTALL.md`.
- [ ] Сделать приватную копию этого репозитория (**Use this template → Create a new repository → Private**) и включить в ней Actions + Workflow permissions: Read and write.
- [ ] Создать релиз `pad2-artifacts`, загрузить `pad2-backup.tar` (или части `.part-*`) и OTA (частями `OTA.zip.part-*` или через `ota_url`), запустить `pad2-kali-blobs-prepare`, добавить свой `ssh-public-key.pub`.
- [ ] Запустить `pad2-kali-all`, скачать `rootfs.img`, `esp-native-dbg.img`, `pad2-uefi-shelf-avb.img` и GPT‑образы, сверить sha256.
- [ ] Записать GPT по разделу «Разметка разделов», прошить `rootfs.img` и `esp-native-dbg.img`, выполнить `fastboot -w`, один раз загрузить Android.
- [ ] Прошить `pad2-uefi-shelf-avb.img` в `boot_a` после проверки через `fastboot boot`, загрузить Kali и выполнить `sudo resize2fs /dev/disk/by-partlabel/linux`.
- [ ] Отключить OTA OxygenOS по разделу «Отключение OTA‑обновлений OxygenOS».

## Безопасность и бэкапы (сделать до любых записей)

Сохраните и проверьте sha256:
- `boot_a.img` (оригинальный), GPT `sda-gpt-primary.img` / `sda-gpt-backup.img`, `recovery_a`;
- ваш OTA‑архив OxygenOS;
- per‑unit данные, без которых не заведутся некоторые узлы: `pad2-blobs.tar` (firmware, sensors, калибровки, «стоковый» boot, `bt_bdaddr`, `wlan_mac` и т.п.), собранный из вашего устройства (чужие блобы не подойдут).
- **Не публикуйте** и не коммитьте эти артефакты: это персональные/калибровочные данные вашего экземпляра.
- Загрузочные разделы (`xbl*`, `tz`, `abl`, `hyp`, `aop`, `uefi`, `devinfo`, `persist`, `modem*`) не изменяются и не прошиваются.

## Сборка образов в GitHub Actions

Все файлы сборки лежат в этом же репозитории: `.github/workflows/`, `scripts/`, `config/` (`usb-dongles.fragment` и прошивки `config/firmware/`), `tools/`, `tests/`. Публичный репозиторий не содержит готовых образов и персональных данных; подробное описание сборки — в [BUILD.ru.md](BUILD.ru.md).

Если коротко:

> Для обычной сборки достаточно запустить один workflow — **`pad2-kali-all`**: он выполнит `pad2-kali-build` (шаг 3), а после его успеха автоматически `pad2-kali-native-esp` (шаг 4). Отдельные workflow оставлены для частичной пересборки.

1. Сделайте **приватную копию** репозитория сборки: на его странице нажмите **Use this template → Create a new repository**, выберите **Private**. В настройках копии включите **Actions** и в *Settings → Actions → General → Workflow permissions* выберите **Read and write permissions** (workflow публикуют результаты в релиз `pad2-artifacts`). Свои бэкапы и blob’ы в публичный репозиторий загружать нельзя.
2. Подготовьте собственные per‑unit данные по `conasg/pad2-os/docs/INSTALL.md` (раздел 2): бэкап разделов и GPT (`pad2-backup/`) и полный OTA OxygenOS вашей версии. **Быстрый путь:** соберите `pad2-backup.tar` (`tar -C <родитель> -cf pad2-backup.tar pad2-backup`), при необходимости разбейте `pad2-backup.tar` и `OTA.zip` на части `split -b 1900M -d -a 2 … .part-`, создайте в приватной копии релиз с тегом `pad2-artifacts`, загрузите туда `pad2-backup.tar` (или части) и `OTA.zip.part-*` (или передайте прямую ссылку на OTA параметром `ota_url`) и запустите workflow **`pad2-kali-blobs-prepare`** — он сам соберёт `pad2-blobs.tar` + `.sha256` и извлечёт `sda-gpt-primary.img`/`sda-gpt-backup.img` в релиз. Останется добавить в релиз свой **публичный** SSH‑ключ `ssh-public-key.pub`. **Ручной путь:** `extract-blobs.sh` + `tools/prepare-inputs.sh --upload …` из репозитория сборки.
3. Запустите workflow **`pad2-kali-build`** (или просто **`pad2-kali-all`**, который сделает шаги 3–4 за один раз). Значения по умолчанию: `kali-linux-default,kali-desktop-xfce,xfce4-xkb-plugin,xserver-xorg-input-synaptics,onboard,x11-utils,gnome-network-displays,dnsmasq-base,nftables,iptables,avahi-daemon,xdg-desktop-portal,xdg-desktop-portal-gtk,xdg-desktop-portal-xapp,gstreamer1.0-plugins-good,gstreamer1.0-plugins-bad,gstreamer1.0-plugins-ugly,gstreamer1.0-libav,gstreamer1.0-tools,gstreamer1.0-pipewire,xserver-xorg-input-libinput,xserver-xorg-video-fbdev,xinput,imagemagick`, `linux` 180 ГиБ, rootfs 16G, `publish_release=true`. Он проверит входы (наличие файлов, sha256, формат SSH‑ключа) и соберёт rootfs (`rootfs.img.zst` в артефакте `pad2-kali-arm64-<run_id>`), UEFI Shelf (`pad2-uefi-shelf-avb.img`), GPT‑образы, UKI и `esp-layout.json` в релизе `pad2-artifacts`. Первый запуск занимает ~1–1,5 часа (ядро ~45–50 минут), повторные — быстрее.
4. Запустите workflow **`pad2-kali-native-esp`** (этот шаг уже выполняется автоматически в `pad2-kali-all`). Если укажете параметр `bt_bdaddr` (`AA:BB:CC:DD:EE:FF`) — он будет подставлен в DTB; иначе адрес берётся из `unit/bt_bdaddr` внутри вашего `pad2-blobs.tar` (или из локального `config/bt_bdaddr`). Адрес проверяется в начале workflow, до сборки ядра. Workflow соберёт рабочую ESP для меню Shelf: `esp-native-dbg.img.xz` и `SHA256SUMS.native` в релизе `pad2-artifacts`.
5. Скачайте итоговые файлы, сверяя sha256 по `SHA256SUMS` / `SHA256SUMS.native`:
   - `rootfs.img` — части `rootfs.img.zst.part-*` из релиза `pad2-artifacts` (склеиваются автоматически: `cat rootfs.img.zst.part-* > rootfs.img.zst`, затем `zstd -d rootfs.img.zst -o rootfs.img`);
   - `esp-native-dbg.img` — распакуйте `esp-native-dbg.img.xz` из релиза (`xz -d esp-native-dbg.img.xz`);
   - `pad2-uefi-shelf-avb.img`, `sda-gpt-primary-new.img`, `sda-gpt-backup-new.img` — из релиза `pad2-artifacts`.

Workflow `pad2-kali-native-esp` собирает ядро `7.3.0-caihong` из `conasg/pad2-linux` (pinned commit из `pad2-os/kernel.lock`) с фрагментами `config/usb-dongles.fragment` и `config/camera-7.3.fragment` и патчами `scripts/patch-kernel-logs.py`, `scripts/patch-pogo-touchpad.py`, `scripts/patch-camera-73.py` (кэш ядра по ключу `caihong-kernel-v8-...`, в котором учтены эти скрипты и фрагменты), модуль панели `panel_novatek_nt36532.ko` с `scripts/patch-nt36532.py`, initramfs с `config/firmware/`, splash и `pad2.dtb` (ramoops + Bluetooth‑адрес). Workflow `pad2-kali-build` собирает Kali rootfs (`kali-rolling` arm64, mmdebstrap) с сервисами/модулями pad2‑os и нашими настройками из `scripts/kali-rootfs-hook.sh`, UEFI Shelf из `pad2-os` и UKI. Камерные модули собираются прямо в ядро 7.3 (`camss` встроен, остальные — `=m` внутри `initramfs`), libcamera и прошивки ставятся `kali-rootfs-hook.sh` в `/opt/caihong-camera-test` и `/usr/lib/firmware`, а `native-esp` собирает согласованный набор `Image.efi`/`pad2.dtb`/`initrd.gz`/`cmdline.utf16`/`LINUX.BIN` в `esp-native-dbg.img` (прошивается в `esp` через `fastboot flash esp` или `dd`). Дополнительные workflow (`pad2-kali-layout`, `pad2-kali-publish-rootfs`, `pad2-kali-blobs-prepare`), помощник `tools/prepare-inputs.sh` и решение частых проблем описаны в [BUILD.ru.md](BUILD.ru.md).

## Разметка разделов

Новый GPT создаётся из `conasg/pad2-os`:

```
gpt-linux.py make --gib 180 --esp-mib 512
```

- `linux` — 180 ГиБ (ext4 `caihong-root`, новый раздел);
- `esp` — 512 МиБ (FAT32, 4096‑байтные сектора, новый раздел);
- `userdata` уменьшается (не меньше 16 ГиБ свободных для Android).

**GPT и ESP генерируются вместе**: ESP хранит стартовый LBA и GUID раздела `linux` (`BOOT0.BIN`); при другом `--gib` образ надо пересобрать.

Запись GPT выполняется из shell'а initramfs UEFI Shelf (USB‑gadget сеть `172.16.42.1`, `telnet 172.16.42.1`) или из root‑shell OrangeFox:

1. `blockdev --getss --getsz /dev/sda` → `4096` и `990289920`;
2. `dd` два диапазона (primary/backup) из `sda-gpt-primary-new.img` / `sda-gpt-backup-new.img` по командам, которые печатает `gpt-linux.py make`;
3. `blockdev --rereadpt` (или `partx -u`), прочитать оба диапазона обратно — sha256 должны совпасть;
4. `reboot -f bootloader`; при отказе ABL — жёсткая перезагрузка.

> **Важно про буквы блочных устройств UFS:** в загруженном Kali буква диска внутренней памяти **может меняться между загрузками** (`sda` ↔ `sdb` — служебный 8‑МБ LUN иногда становится `/dev/sda`, а основной 472‑ГБ накопитель `/dev/sdb`, или наоборот). В скриптах и ручных командах внутри Kali никогда не привязывайтесь жёстко к `/dev/sda16`: ищите ESP по метке **`/dev/disk/by-label/PAD2ESP`** (или `findfs LABEL=PAD2ESP`) и обязательно проверяйте размер раздела (`537899008` байт) и содержимое до записи. В среде самого initramfs UEFI Shelf блочное имя своё — сверяйте его по `cat /proc/partitions` и размеру `blockdev --getss --getsz` (ожидается логический сектор `4096`).

## Установка

### 1. Прошить rootfs и ESP (fastboot)

```
adb reboot bootloader
fastboot getvar current-slot          # ожидается a
fastboot getvar partition-size:linux  # 188743680 KiB (180 GiB)
fastboot flash linux rootfs.img
fastboot flash esp   esp-native-dbg.img
fastboot -w
```

После `fastboot -w` один раз загрузите Android — убедитесь, что OxygenOS стартует (userdata пересоздан под уменьшенный размер).

### 2. Shelf в boot_a

```
fastboot boot pad2-uefi-shelf-avb.img      # сначала RAM-загрузка для проверки меню
# после проверки, что меню Kali/Android появляется и Android грузится:
fastboot flash boot_a pad2-uefi-shelf-avb.img
```

`boot_b` и остальные разделы не трогаем. Меню: Kali (по умолчанию, таймаут 15 с) / Android. Управление из Kali: `caihong-boot default linux|android`, `caihong-boot restart android`.

### 3. Первый запуск Kali

- Учётные данные по умолчанию: `kali` / `kali` — смените пароль (`passwd`), SSH‑ключ добавьте в `~/.ssh/authorized_keys`.
- Расширить корень на весь раздел: `sudo resize2fs /dev/disk/by-partlabel/linux`.
- Проверить: `systemctl --failed`, дисплей/тач, Wi‑Fi, звук, Bluetooth, зарядку.

## Обновление ESP без fastboot (из Kali)

```
scp esp-native-dbg-<run>.img.xz kali@<ip>:/tmp/esp-new.img.xz
# на планшете, под sudo:
dd if=<img> of=/dev/disk/by-partlabel/esp bs=4M conv=fsync
cmp -n <size> <img> /dev/disk/by-partlabel/esp
fsck.fat -n /dev/disk/by-partlabel/esp
```

Так обновляются ядро/initramfs/прошивки в ESP — без переустановки rootfs. Перед `dd` сверяйте sha256 образа; прошивка должна быть сделана при размонтированном ESP.

## Бэкап `/home`, сброс Kali и возврат к чистому состоянию

В Linux нет кнопки «сбросить до заводских настроек», как в Android или Windows. Чистое состояние Kali в нашей схеме — это исходный `rootfs.img`, залитый в раздел `linux`; ESP, GPT и Android при этом не трогаются. Перед сбросом сохраните свои файлы и настройки.

### 0. Резерв до переустановки

Переустановка Kali — это запись нового `rootfs.img` в раздел `linux` (весь rootfs заменяется). До прошивки обязательно оставьте на компьютере или флешке:
- старые рабочие образы: `rootfs.img`, `esp-native-dbg.img`, `pad2-uefi-shelf-avb.img`, `sda-gpt-primary-new.img`, `sda-gpt-backup-new.img` и полный per-unit бэкап разделов (`pad2-backup/`);
- архивы `/home/kali` и ваших настроек из `/etc` (команды в следующем пункте).

Если новый образ не устроит, старый `rootfs.img` (и при необходимости старый ESP) можно залить обратно — Android и GPT при этом не пострадают.

### 1. Сохранить `/home/kali` и ESP

```bash
# на планшете в Kali: архив домашнего каталога
tar -C /home -czf /tmp/kali-home-$(date +%F).tar.gz kali
# скопируйте архив на компьютер (пока он ещё на планшете!)
scp /tmp/kali-home-*.tar.gz <user>@<pc>:/backup/
# или синхронизация каталога целиком:
rsync -aH /home/kali/ <user>@<pc>:/backup/kali-home/

# по желанию — резервная копия ESP (в DTB записан ваш Bluetooth-адрес)
sudo dd if=/dev/disk/by-partlabel/esp of=/tmp/esp-backup.img bs=4M status=progress
scp /tmp/esp-backup.img <user>@<pc>:/backup/

# по желанию — ваши правки в /etc (тачпад, модуль клавиатуры, сервисы, polkit)
sudo tar -C /etc -czf /tmp/kali-etc-$(date +%F).tar.gz \
  X11/xorg.conf.d systemd/system polkit-1/rules.d 2>/dev/null || true
scp /tmp/kali-etc-*.tar.gz <user>@<pc>:/backup/
```

Если в `/etc` на вашем планшете есть дополнительные правки (например, `/etc/pad2-pogo-kbd/` или свои правила udev/NetworkManager), добавьте их в команду `tar` или сохраните весь `/etc` целиком. Готовый помощник: `sudo bash tools/backup-kali-userdata.sh` — складывает `/home/kali` и выбранные каталоги `/etc` в `/tmp/pad2-backup-<дата>/` вместе с `SHA256SUMS`.

`/tmp` очищается при перезагрузке, поэтому копируйте архив на компьютер/флешку до прошивки.

### 2. Перезалить чистый `rootfs.img`

С компьютера, когда планшет в Kali (или в Android — принцип тот же):

```bash
adb reboot bootloader
fastboot getvar current-slot          # ожидается a
fastboot flash linux rootfs.img       # ТОЛЬКО раздел linux; Android и ESP не затрагиваются
fastboot reboot
```

> **Не выполняйте `fastboot -w` для сброса Kali** — эта команда стирает `userdata` Android, а не раздел `linux`. Она нужна только если вы осознанно хотите очистить данные Android (на Kali это не влияет).
> Не прошивайте OTA и разделы загрузочной цепочки; после сброса снова загрузите Android и проверьте, что OTA по-прежнему отключены.

После первой загрузки Kali (учётные данные по умолчанию `kali` / `kali`, если вы не меняли их в сборке):

```bash
sudo resize2fs /dev/disk/by-partlabel/linux
```

Если `rootfs.img` собран из нашего шаблона `pad2-kali-build`, все настройки Pad 2 (яркость, udev-имена донглов, USB2-режим rtw88, выключенный Wi‑Fi powersave, раскладка `us,ru`) уже внутри; вручную их настраивать не нужно. Ваш SSH-публичный ключ из сборки также уже добавлен в `~/.ssh/authorized_keys`.

### 3. Вернуть файлы из бэкапа

```bash
scp <user>@<pc>:/backup/kali-home-YYYY-MM-DD.tar.gz /tmp/
sudo tar -C / -xzf /tmp/kali-home-YYYY-MM-DD.tar.gz
sudo chown -R kali:kali /home/kali
```

### 4. Сброс только Android (при необходимости)

Android сбрасывается своими средствами (например, `fastboot -w` или через recovery) — это очищает только `userdata` Android, раздел Kali `linux` и ESP остаются на месте. **OTA OxygenOS после этого всё равно не устанавливайте** (anti-rollback).

## Wi‑Fi: 5 ГГц и USB‑донглы

Имена интерфейсов закреплены udev‑правилами (`/etc/udev/rules.d/70-rtl8xxxu-name.rules`, `70-rtw88-name.rules`):

| Интерфейс | Устройство / драйвер | Диапазоны |
| --- | --- | --- |
| `wlan0` | встроенный Qualcomm `ath12k` | 2.4 + 5 ГГц (Wi‑Fi 7) |
| `wlanac` | Tenda U12 `2604:0012`, `rtw88_8812au` | 2.4 + 5 ГГц, USB2‑режим |
| `wlanac2` | комбо `0bda:0823`, `rtw88_8821au` | 2.4 + 5 ГГц (+ Bluetooth) |
| `wlanusb` | `0bda:818b`, `rtl8xxxu` | только 2.4 ГГц |

Профили NetworkManager привязывайте к имени интерфейса (`connection.interface-name`) и задавайте приоритеты, чтобы донглы не перехватывали профиль встроенного Wi‑Fi. Для USB‑донглов удобно ставить `ipv4.never-default yes` и метрику 700+, чтобы default route оставался за встроенным адаптером. Конкретные имена профилей и параметры сети у каждого свои.

Диагностика:

```
iw dev wlan0 link
iw dev wlan0 get power_save        # должно быть off
nmcli -t -f DEVICE,STATE,CONNECTION device | grep wlan
ping -I wlan0 -c 100 -W 2 -i 0.2 <IP_шлюза>
```

Результаты замеров на нашем экземпляре (5 ГГц, обычный эфир):

- `wlan0` (встроенный `ath12k`, VHT 2×2, 173/173 Мбит/с, −55…−60 дБм): 100 пингов — 0 % потерь, min/avg/max = 1.9 / 6.5 / 42 мс (после прогрева 30 пингов: avg 3.1, max 5.6 мс). На 2.4 ГГц в тех же условиях были потери до 3 % и avg 23–100 мс — встроенный Wi‑Fi лучше держать на 5 ГГц.
- `wlanac2` (комбо 8821AU, VHT 1×1, −68 дБм): 100 пингов — 0 % потерь, min/avg/max = 1.0 / 2.9 / 59 мс (1 пакет ≥ 50 мс).
- `wlanac` (Tenda U12, 8812AU, VHT 2×2, −54 дБм): 10 пингов — 0 % потерь, avg ~36 мс, max 293 мс (замер сразу после подключения).

Выводы:

- основной Wi‑Fi — встроенный `wlan0` на 5 ГГц; USB‑донглы подключайте как запасной/дополнительный канал с `never-default` и высокой метрикой, чтобы default route оставался за встроенным;
- небольшие единичные выбросы RTT (до ~50–300 мс) при 0 % потерь — нормальная особенность общего эфира; замеряйте после прогрева ассоциации;
- Tenda U12 держите в USB2‑режиме (`/etc/modprobe.d/rtw88-usb-usb2.conf`: `options rtw88_usb switch_usb_mode=0`): на USB3‑шине планшета возможны EPROTO/сбросы;
- RTL8192EU (`wlanusb`) — только 2.4 ГГц.

## Miracast: трансляция на ТВ

В образе есть трансляция экрана на ТВ/приёмник Miracast (проверено на универсальном ТВ‑донгле Miracast):

- на рабочем столе лежит ярлык **«Трансляция на ТВ (Miracast)»**, на верхней панели Xfce — иконка монитора (launcher `2400`); оба запускают `/usr/local/bin/pad2-miracast`;
- обёртка запускает пропатченный `/opt/pad2-miracast/bin/gnome-network-displays` с максимальными проверенными настройками по умолчанию: `PAD2_WFD_RES=1920x1080@30`, `PAD2_WFD_BITRATE=4096` (кбит/с);
- откроется окно **Network Displays** со списком приёмников: выберите свой ТВ‑донгл и подождите несколько секунд.

Что важно знать:

- для P2P‑соединения используется 2.4 ГГц канал 6; обычное подключение планшета к Wi‑Fi на 5 ГГц при этом можно не отключать;
- если приёмник не находится, проверьте, что он включён и никто другой в него не транслирует, затем перезапустите ярлык;
- по умолчанию в образ ставятся пакеты `gnome-network-displays`, `dnsmasq-base`, `nftables`, `iptables`, `avahi-daemon`, `xdg-desktop-portal`, `xdg-desktop-portal-gtk`, `xdg-desktop-portal-xapp`, `gstreamer1.0-plugins-good`, `gstreamer1.0-plugins-bad`, `gstreamer1.0-plugins-ugly`, `gstreamer1.0-libav`, `gstreamer1.0-tools`, `gstreamer1.0-pipewire`; правило polkit `/etc/polkit-1/rules.d/50-nm-kali.rules` разрешает пользователю `kali` управлять NetworkManager без запроса пароля;
- пропатченный `gnome-network-displays` собирается в CI из исходников 0.99.0 скриптами `scripts/build-pad2-miracast.sh` и `scripts/patch-gnome-network-displays.py` (читает переменные `PAD2_WFD_RES` и `PAD2_WFD_BITRATE`); готовый бинарник в публичный репозиторий не кладётся, а запекается в `rootfs.img`;
- для экспериментов с качеством: `sudo env PAD2_WFD_RES=1280x720@60 PAD2_WFD_BITRATE=4096 /usr/local/bin/pad2-miracast`;
- **Задержка:** на нашем ТВ‑донгле (универсальный комплект ONE PRO, плата `MATE_DT257W_RX_V06`, SoC AM8268D) картинка заметно запаздывает; 1080p/720p, 60/30 fps, 5 ГГц и отключение композитора улучшения не дали. Публичной прошивки донгла нет — **прошивку донгла не трогаем**. Это ограничение беспроводного Miracast‑донгла, а не Kali. Альтернатива без задержки — проводной USB‑C → HDMI/DisplayPort, но DP alt‑mode на Pad 2 пока не доработан (см. «Ограничения»).

## Экранная клавиатура Onboard

- пакет `onboard` запускается свёрнутым в трей (`show-status-icon=true`, `start-minimized=true` в `/usr/share/glib-2.0/schemas/99-pad2-kali.gschema.override`), автозапуск — `~/.config/autostart/onboard.desktop`;
- после перезапуска панели Xfce (`xfce4-panel --restart`) иконка Onboard иногда теряется; пользовательский сервис `onboard-panel-guard.service` (скрипт `/usr/local/bin/onboard-panel-guard.sh`) следит за PID панели, перезапускает Onboard и возвращает клавиатуру в скрытое состояние, если она была скрыта;
- проверить/перезапустить вручную: `systemctl --user status onboard-panel-guard.service`, `systemctl --user restart onboard-panel-guard.service`.

## Отключение OTA‑обновлений OxygenOS (anti‑rollback)

После установки Shelf в `boot_a` и изменённой разметки ставить OTA OxygenOS нельзя: обновление может перезаписать загрузчик/разметку или привести к необратимому откату. Автоматические обновления лучше отключить.

Подключитесь к загруженному Android по ADB (USB или по Wi‑Fi: включить «Отладка по Wi‑Fi», затем `adb pair <IP>:<порт_сопряжения> <код>` и `adb connect <IP>:<порт_подключения>`; порты сопряжения и подключения разные). Сначала убедитесь, что это нужное устройство:

```
adb shell getprop ro.product.model    # должно быть OPD2403
```

Отключение (всё обратимо):

```
adb shell settings put global ota_disable_automatic_update 1
adb shell pm suspend --user 0 com.oplus.romupdate
adb shell am force-stop com.oplus.ota
```

Проверка:

```
adb shell settings get global ota_disable_automatic_update   # 1
adb shell settings get global can_update_at_night             # 0
adb shell dumpsys package com.oplus.romupdate | grep 'User 0:' # suspended=true
```

- `ota_disable_automatic_update=1` — системный флаг запрета автоматических OTA;
- `pm suspend --user 0 com.oplus.romupdate` — приостанавливает фоновый сервис обновлений (`suspended=true`);
- `am force-stop com.oplus.ota` — останавливает приложение «Обновление системы».

**Ограничение OxygenOS 16:** пакет `com.oplus.ota` защищён производителем. Через ADB shell без root его нельзя ни отключить (`pm disable-user --user 0 com.oplus.ota` возвращает `new state: default`), ни приостановить (`pm suspend` → `false`, `isWhiteApp: true`), ни удалить для пользователя 0 (`pm uninstall --user 0 com.oplus.ota` → `DELETE_FAILED_INTERNAL_ERROR`), ни скрыть (`pm hide` → `SecurityException`, нужны права `MANAGE_USERS`). `com.oplus.cota` обычно уже отключён. Поэтому дополнительно не нажимайте «Загрузить и установить» в приложении «Обновление системы»/настройках OxygenOS и выключите там автообновление, если доступно.

Вернуть как было (если когда‑нибудь понадобится):

```
adb shell settings put global ota_disable_automatic_update 0
adb shell pm unsuspend --user 0 com.oplus.romupdate
```

Проверено на `OPD2403_16.0.5.1302(EX01)`; на другой версии OxygenOS имена пакетов могут отличаться — проверьте `adb shell pm list packages | grep -iE 'ota|rom'`.

## Наши доработки (что понадобилось именно для Pad 2)

Настройки из этого раздела (яркость, udev‑имена донглов, `switch_usb_mode=0`, Wi‑Fi powersave off, раскладка `us,ru`, synaptics‑тачпад, Miracast, Onboard) уже применяются автоматически при сборке `rootfs.img` через `scripts/kali-rootfs-hook.sh` — вручную их повторять не нужно.

- **Панель** (`scripts/patch-nt36532.py`): панель, оставленная загрузчиком включённой, переинициализируется power‑cycle'ом в `prepare()` (иначе шум/полосы). Параметр `full_init_on_inherit=1`.
- **Яркость**: после перезагрузки `systemd-backlight` мог восстановить минимальный шаг (409/2047, «чёрный экран»). Решение: замаскировать `systemd-backlight@backlight:ktz8866-backlight.service` и выставлять 30 % (614) при загрузке сервисом `brightness-init.service`.
- **Тихие логи загрузки** (`scripts/patch-kernel-logs.py`): `splash: timing engines did not stop…`, `bootloader display NOT stopped`, одиночная `dsi_err_worker status=4` (FIFO) переводятся в debug; `unbalanced disables for vsn_5p5` — балансировкой `regulator_bulk_enable`/`disable` в патче панели.
- **Wi‑Fi USB‑донглы**: в конфиг ядра добавлены `RTL8XXXU`, `RTW88_8812AU`, `RTW88_8821AU` (`config/usb-dongles.fragment`), прошивки — в initramfs (`config/firmware/`). Итог:
  - `0bda:818b` (RTL8192EU) → `rtl8xxxu` → `wlanusb`;
  - `2604:0012` (Tenda U12, RTL8812AU) → `rtw88_8812au` → `wlanac`, с `options rtw88_usb switch_usb_mode=0` (`/etc/modprobe.d/rtw88-usb-usb2.conf`) — на USB3‑шине планшета свисток нестабилен, в USB2 работает;
  - `0bda:0823` (RTL8821AU combo) → `rtw88_8821au` → `wlanac2`; его Bluetooth‑часть (RTL8821A) → `btrtl`: в `config/firmware/rtl_bt/` кладутся `rtl8821a_fw.bin` и `rtl8821a_config.bin` (из `firmware-realtek`), после чего в `bluetoothctl list` рядом со встроенным QCA появляется второй контроллер Realtek.
  - Правила udev: `70-rtl8xxxu-name.rules`, `70-rtw88-name.rules`; NetworkManager‑профили привязаны к именам интерфейсов; `wlan0` всегда остаётся за встроенным ath12k.
  - Вендорские OOT‑драйверы (`88XXau`, `8192eu`) не используются: на этом планшете они вызывают тихий сброс (в `blacklist`).
- **Клавиатура**: русская раскладка — `/etc/default/keyboard` (`XKBLAYOUT="us,ru"`, `XKBOPTIONS="grp:alt_shift_toggle"`) + канал xfconf `keyboard-layout` (`XkbLayout` `us,ru`, `XkbOptions` `grp:alt_shift_toggle`).
- **Оригинальная клавиатура Smart Keyboard с тачпадом (OPK2402, pogo-пины)**: драйвер `oneplus-pogo-kbd` в `pad2-linux` рассчитан на прошивку `KA026_A_1.5.7`; в `KA026_A_1.5.2` перед `count/buttons` идут 2 лишних байта timestamp (`5n+4` вместо `5n+2`). Патч `scripts/patch-pogo-touchpad.py` (применяется при сборке ядра в workflow) поддерживает оба формата. Для поведения «как на ноутбуке» в образ ставятся `xserver-xorg-input-synaptics` и `/etc/X11/xorg.conf.d/80-oneplus-pogo-touchpad.conf`: одиночный тап — левый клик, тап в правом нижнем углу — правый клик, два пальца — прокрутка, двух/трёхпальцевые тапы отключены, скорость курсора настроена (`MinSpeed 1.1`, `MaxSpeed 1.95`, `AccelFactor 0.07`). В свежем образе пропатченный модуль уже лежит в ядре/initramfs; на уже установленной системе без перепрошивки его можно положить в `/etc/pad2-pogo-kbd/oneplus-pogo-kbd.ko` и поднимать сервисом `pad2-pogo-module.service` до запуска udev.
- **Внешний вид и клавиатура X11** (`config/kali/home/`, `scripts/kali-rootfs-hook.sh`): в образ ставятся `xserver-xorg-input-libinput`, `xinput`, `xserver-xorg-video-fbdev`; без `libinput` Xorg пишет для клавиатуры Smart Keyboard `No input driver specified, ignoring this device` и клавиши не работают (тачпад при этом работает через synaptics). Восстановлены старые настройки Xfce: масштаб 2× (`/Gdk/WindowScalingFactor=2`), `Xft/DPI=110`, панель с ярлыками и Miracast, обои Kali, qterminal, autostart (`caihong-no-blank`, `blueman-applet`, `onboard`, отключённый screensaver), `QT_SCALE_FACTOR=2` в `/etc/environment`, увеличенные вдвое PNG темы `Kali-Dark/xfwm4` (оригинал в `/usr/share/themes/Kali-Dark.orig`), polkit-правило `50-nm-wifi-scan-kali.rules`.
- **Miracast** (`scripts/build-pad2-miracast.sh`, `scripts/patch-gnome-network-displays.py`, `config/kali/`): в CI собирается пропатченный `gnome-network-displays` с поддержкой `PAD2_WFD_RES`/`PAD2_WFD_BITRATE`; обёртка `/usr/local/bin/pad2-miracast`, ярлык на рабочем столе и launcher `2400` на панели Xfce, polkit‑правило для NetworkManager и пакеты Miracast запекаются в `rootfs.img`.
- **Onboard**: сторожевая служба `onboard-panel-guard.service` + скрипт `/usr/local/bin/onboard-panel-guard.sh`, автозапуск свёрнутой клавиатуры и gschema‑override запекаются в образ.
- **Инициализация**: initramfs монтирует tmpfs поверх `/usr/lib/modules` и `/usr/lib/firmware` (объединяя initramfs и rootfs), поднимает USB‑gadget сеть `172.16.42.1` для отладки, затем `switch_root` в rootfs с ext4‑меткой `caihong-root`.

## Если что-то пошло не так

Типовые ошибки workflow сборки (подробнее — в [BUILD.ru.md](BUILD.ru.md)):

- **`release not found` / `не удалось скачать ... из релиза pad2-artifacts`** — в приватной копии нет релиза с тегом `pad2-artifacts` или в нём не хватает файлов. Создайте релиз: *Releases → Draft a new release → tag `pad2-artifacts` → Publish release*; для `pad2-kali-build`/`pad2-kali-native-esp` в релизе должны быть `pad2-blobs.tar`, `pad2-blobs.tar.sha256`, `sda-gpt-primary.img`, `sda-gpt-backup.img`, `ssh-public-key.pub` (а для `pad2-kali-native-esp` ещё `esp-layout.json`, который публикует `pad2-kali-build`).
- **`pad2-kali-blobs-prepare`: не найден `pad2-backup.tar` или `OTA.zip`** — загрузите `pad2-backup.tar` (архив папки `pad2-backup`, созданный `tar -C <родитель> -cf pad2-backup.tar pad2-backup`) или его части `pad2-backup.tar.part-*`, а также `OTA.zip.part-*` (или укажите `ota_url`) в релиз. Большие файлы режутся `split -b 1900M -d -a 2 <файл> <файл>.part-`.
- **`в pad2-backup.tar нет partitions/persist.img`** — архив собран не из папки `pad2-backup` или бэкап неполный; пересоздайте `pad2-backup` через `backup_partitions.sh`/`collect_inventory.sh`.
- **`sha256sum -c` не проходит (`SHA256SUMS` бэкапа или `pad2-blobs.tar`)** — файл повреждён/пересобран без обновления `.sha256`: для бэкапа повторите бэкап, для blob’ов перезапустите `pad2-kali-blobs-prepare` или `tools/prepare-inputs.sh --upload`.
- **`ssh-public-key.pub не похож на публичный SSH-ключ`** — в релиз загружен приватный ключ или не `.pub`; проверьте `ssh-keygen -l -f ssh-public-key.pub` и загрузите `~/.ssh/pad2_kali_ed25519.pub` под именем `ssh-public-key.pub`.
- **`Bluetooth-адрес не задан или неверного формата`** — укажите `bt_bdaddr` (`AA:BB:CC:DD:EE:FF`) при запуске `pad2-kali-native-esp`/`pad2-kali-all` или добавьте `unit/bt_bdaddr` в `pad2-blobs.tar`. Адрес проверяется в начале workflow, до сборки ядра.
- **`esp-layout.json повреждён или не является JSON` / файла нет** — сначала успешно выполните `pad2-kali-build` (или `pad2-kali-all`): он публикует `esp-layout.json` в релиз; после `pad2-kali-layout` обязательно перезапустите `pad2-kali-native-esp`.
- **Workflow падает на создании релиза/загрузке (`403`/`Resource not accessible`) или не запускается** — включите Actions и в *Settings → Actions → General → Workflow permissions* выберите **Read and write permissions**; для приватной копии также проверьте лимиты Actions.
- **Первый запуск `pad2-kali-build`/`pad2-kali-all` идёт ~1–1,5 часа** — это нормально: собирается ядро (~45–50 минут) и rootfs; повторные запуски используют кэш. `pad2-kali-native-esp` без кэша ядра тоже идёт ~45–50 минут, с кэшем — несколько минут.
- **`gpt-linux.py check` не проходит** — загружены не оригинальные `sda-gpt-primary.img`/`sda-gpt-backup.img` или они повреждены; используйте дампы из своего проверенного бэкапа.
- **Планшет не виден в `adb`/`fastboot`** — проверьте кабель/порт USB‑2.0 (USB 3 в fastboot может ронять ABL), драйверы и разрешение отладки; в fastboot используйте `fastboot devices`, в Android — `adb devices`.
- **Публичный репозиторий и приватность** — не делайте свою копию публичной после загрузки per‑unit файлов и не прикладывайте `pad2-blobs.tar`, GPT‑дампы, OTA и свои образы ни к issue, ни к релизам публичных репозиториев.

## Ограничения

Это известные ограничения железа/upstream, а не ошибки установки:

- **Miracast** — работает, но на нашем ТВ‑донгле есть заметная задержка; настройки качества (1080p/720p, 60/30 fps, 5 ГГц) её не устраняют, а публичной прошивки донгла нет — донгл не перепрошиваем. Для картинки без задержки нужен проводной USB‑C → HDMI/DP, но DP alt‑mode пока не доработан (следующий пункт).
- **Камера** — работает на ядре `7.3.0-caihong` с портированным в CI камерным стеком 7.4 (`camss`, BPS, ICP и сенсоры). При сборке из этого шаблона `camera-stack.tar.gz` и ядро 7.4 не нужны: драйверы, libcamera и прошивки берутся из публичных источников (`Osilvfe/linux`, `Osilvfe/libcamera`, `Osilvfe/caihong-linux-rootfs`) с проверкой SHA-256. Для обновления существующей установки с камерой на 7.4 нужно прошить **и `rootfs.img`, и новый `esp-native-dbg.img`** (камерные модули находятся внутри `initrd.gz` на ESP, а не только в rootfs). Откат — `fastboot flash esp` предыдущим рабочим `esp-native-dbg.img`. Напоминание про ручное обновление файлов на ESP: Shelf проверяет манифест `LINUX.BIN` (размеры и SHA-256 `Image.efi`, `pad2.dtb`, `initrd.gz`, `cmdline.utf16`, CRC32 самого манифеста); после любой замены этих файлов пересчитайте `LINUX.BIN` (`pad2-os/uefi/boot/prepare-linux-manifest.py`), иначе загрузка остановится с `Image.efi failed (Compromised Data)`.
- **Видеовыход через USB‑C (DP alt‑mode)** — не работает; нужна отдельная доработка `msm` DP + UCSI + DTS. Зарядка, данные по USB и USB‑хаб при этом работают.
- **Аппаратный RTC PMK8550 только для чтения** — по `docs/SAFETY.md` его нельзя переводить в режим записи; offline-время восстанавливается userspace‑сервисом `caihong-rtc-offset` из `/var/lib/caihong-rtc/offset`, при наличии сети время синхронизируется по NTP.
- **Спящий режим отключён** — планшет не уходит в глубокий сон; учитывайте расход батареи.
- **Зарядка одновременно с USB‑донглом** — только через USB‑C хаб с PD‑входом; простой пассивный сплиттер «2 в 1» не подходит (порт переключает роль host/sink, USB‑шина перезагружается).
- **Пакет `com.oplus.ota` в OxygenOS 16 защищён производителем** — без root его нельзя отключить, приостановить, удалить для пользователя 0 или скрыть через ADB shell (проверено: `pm disable-user` → `default`, `pm suspend` → `false`, `pm uninstall --user 0` → `DELETE_FAILED_INTERNAL_ERROR`, `pm hide` → `SecurityException`). Поэтому OTA отключены насколько это возможно без root: `ota_disable_automatic_update=1`, `com.oplus.romupdate` suspended, `com.oplus.ota` остановлен; не нажимайте «Загрузить и установить» вручную.
- **Не обновляйте OTA после установки** (anti‑rollback) — см. раздел «Отключение OTA‑обновлений OxygenOS».

## Откат

- Вернуть Android‑загрузку: `fastboot flash boot_a <исходный boot_a.img>` (из Android `adb reboot bootloader`).
- Вернуть старый ESP: залить предыдущий `esp-native-dbg-*.img` тем же `dd`/`fastboot flash esp`.
- Вернуть GPT/userdata: исходные дампы GPT + `fastboot -w` (данные userdata будут потеряны).
- EDL не использовать.

## Ссылки

- `conasg/pad2-os` — UEFI Shelf, скрипты pad2 (`gpt-linux.py`, build‑*), blobs.
- `conasg/pad2-linux` — ядро 7.3 для caihong.
- `Osilvfe/linux` — исходники GPL-драйверов камеры (версии 7.4, коммит `13eb708bbb65`), переносимые в ядро 7.3 скриптом `scripts/patch-camera-73.py`.
- `Osilvfe/libcamera` — публичные исходники `libcamera 0.7.2+caihong` (коммит `b297636af143`), из которых CI собирает libcamera и GStreamer-плагин (`scripts/build-libcamera-caihong.sh`).
- `Osilvfe/caihong-linux-rootfs` — публичный источник прошивки `CAMERA_ICP.mbn` и таблиц `bps-striping-*` (`scripts/fetch-camera-firmware.sh`).
- [Invoker89/oneplus-pad-2-kali-install](https://github.com/Invoker89/oneplus-pad-2-kali-install) — этот репозиторий: инструкция и файлы сборки (workflow, скрипты, патчи, конфиг и прошивки для донглов); приватные per‑unit данные в него не входят.
- Английская версия полной инструкции — [FULL.en.md](FULL.en.md).
