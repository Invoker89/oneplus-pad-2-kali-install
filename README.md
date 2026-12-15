# Установка Kali Linux на планшет OnePlus Pad 2

Пошаговая инструкция по установке нативной Kali Linux (`kali-rolling`, arm64) на OnePlus Pad 2 (OPD2403, кодовое имя `caihong`, Snapdragon 8 Gen 3 / SM8650) с сохранением Android (OxygenOS) и выбором ОС при загрузке.

> **Только для OPD2403 (`caihong`).** Не подходит для OnePlus Pad 2 Pro (`OPD2413`, `erhai`) и других устройств.
> Все действия — на ваш риск. Никогда не прошивайте OTA/образы загрузочной цепочки (`xbl*`, `tz`, `abl`, `hyp`, `aop`, `uefi`, `devinfo`, `persist`, `modem*`) и не используйте EDL: возможен необратимый откат/окирпичивание.

## Что получится

- Kali Linux работает нативно (без proot/termux) на отдельном разделе `linux` (ext4, метка `caihong-root`), со своим ядром `7.3.0-caihong` (форк `pad2-linux`) и initramfs на отдельном разделе `esp` (FAT32, 512 МиБ).
- Android остаётся на своих разделах (`boot_b`, `userdata` и т.д.) без изменений.
- При загрузке показывается меню UEFI Shelf (`boot_a`): **Kali** (по умолчанию) или **Android**. Меню ждёт 15 секунд.
- В Kali работают: дисплей и тач, встроенный Wi‑Fi 7 (ath12k, 5 ГГц), Bluetooth, звук, датчики, зарядка через USB‑C (PD), USB‑донглы Wi‑Fi (Realtek 8192EU/8812AU/8821AU) через встроенные драйверы ядра.
- Спящий режим отключён; зарядка возможна через USB‑C хаб с PD.

## Требования

- OnePlus Pad 2 `OPD2403` (`caihong`), OxygenOS с уже разблокированным загрузчиком (fastboot).
- Компьютер с USB‑2.0 кабелем/хабом (USB 3 в fastboot может ронять ABL), `fastboot`, `adb`, `python3`.
- Оригинальный полный бэкап разделов и OTA ровно вашей версии OxygenOS — для откатов и извлечения собственных (per‑unit) бинарников.
- Аккаунт GitHub и приватный репозиторий сборки: сборка ядра/rootfs/ESP идёт в GitHub Actions (ARM64‑раннеры), локальная кросс‑сборка не требуется.
- Запас времени (~1 час) и стабильное питание.

## Безопасность и бэкапы (сделать до любых записей)

Сохраните и проверьте sha256:
- `boot_a.img` (оригинальный), GPT `sda-gpt-primary.img` / `sda-gpt-backup.img`, `recovery_a`;
- ваш OTA‑архив OxygenOS;
- per‑unit данные, без которых не заведутся некоторые узлы: `pad2-blobs.tar` (firmware, sensors, калибровки, «стоковый» boot, `bt_bdaddr`, `wlan_mac` и т.п.), собранный из вашего устройства (чужие блобы не подойдут).
- **Не публикуйте** и не коммитьте эти артефакты: это персональные/калибровочные данные вашего экземпляра.
- Загрузочные разделы (`xbl*`, `tz`, `abl`, `hyp`, `aop`, `uefi`, `devinfo`, `persist`, `modem*`) не изменяются и не прошиваются.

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

## Сборка образов в GitHub Actions

В приватном репозитории сборки (`Invoker89/pad2-kali-build`, workflow `pad2-kali-native-esp`) используются `conasg/pad2-os` (pinned) и `conasg/pad2-linux` (pinned commit ядра):

1. ядро `7.3.0-caihong` (конфиг USB‑донглов — `config/usb-dongles.fragment`, кэш ядра по ключу);
2. модуль панели `panel_novatek_nt36532.ko` с патчем `scripts/patch-nt36532.py` (power‑cycle унаследованной панели — иначе артефакты/полосы на экране);
3. патч `scripts/patch-kernel-logs.py` (тихие логи загрузки) и прошивки в initramfs (`config/firmware/…`: rtl8192eu, rtw88/8812a, 8821a);
4. initramfs + `EFI/PAD2/LINUX` (`Image.efi`, `pad2.dtb` с правкой ramoops и Bluetooth‑адресом, `initrd.gz`, `cmdline.utf16`, манифест `LINUX.BIN`) и `esp-native-dbg.img.xz`.

Rootfs Kali (`rootfs.img`, ext4 `caihong-root`) собирается отдельным workflow (`pad2-kali-build`) из `kali-rolling` arm64 (mmdebstrap) с сервисами/модулями pad2-os. UEFI Shelf — `pad2-uefi-shelf-avb.img` из pad2-os.

## Установка

### 1. Прошить rootfs и ESP (fastboot)

```
adb reboot bootloader
fastboot getvar current-slot          # ожидается a
fastboot getvar partition-size:linux  # 188743680 KiB (180 GiB)
fastboot flash linux rootfs.img
fastboot flash esp   esp.img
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

## Наши доработки (что понадобилось именно для Pad 2)

- **Панель** (`scripts/patch-nt36532.py`): панель, оставленная загрузчиком включённой, переинициализируется power‑cycle'ом в `prepare()` (иначе шум/полосы). Параметр `full_init_on_inherit=1`.
- **Яркость**: после перезагрузки `systemd-backlight` мог восстановить минимальный шаг (409/2047, «чёрный экран»). Решение: замаскировать `systemd-backlight@backlight:ktz8866-backlight.service` и выставлять 70 % (1432) при загрузке сервисом `brightness-init.service`.
- **Тихие логи загрузки** (`scripts/patch-kernel-logs.py`): `splash: timing engines did not stop…`, `bootloader display NOT stopped`, одиночная `dsi_err_worker status=4` (FIFO) переводятся в debug; `unbalanced disables for vsn_5p5` — балансировкой `regulator_bulk_enable`/`disable` в патче панели.
- **Wi‑Fi USB‑донглы**: в конфиг ядра добавлены `RTL8XXXU`, `RTW88_8812AU`, `RTW88_8821AU` (`config/usb-dongles.fragment`), прошивки — в initramfs (`config/firmware/`). Итог:
  - `0bda:818b` (RTL8192EU) → `rtl8xxxu` → `wlanusb`;
  - `2604:0012` (Tenda U12, RTL8812AU) → `rtw88_8812au` → `wlanac`, с `options rtw88_usb switch_usb_mode=0` (`/etc/modprobe.d/rtw88-usb-usb2.conf`) — на USB3‑шине планшета свисток нестабилен, в USB2 работает;
  - `0bda:0823` (RTL8821AU combo) → `rtw88_8821au` → `wlanac2`.
  - Правила udev: `70-rtl8xxxu-name.rules`, `70-rtw88-name.rules`; NetworkManager‑профили привязаны к именам интерфейсов; `wlan0` всегда остаётся за встроенным ath12k.
  - Вендорские OOT‑драйверы (`88XXau`, `8192eu`) не используются: на этом планшете они вызывают тихий сброс (в `blacklist`).
- **Клавиатура**: русская раскладка — `/etc/default/keyboard` (`XKBLAYOUT="us,ru"`, `XKBOPTIONS="grp:alt_shift_toggle"`) + канал xfconf `keyboard-layout` (`XkbLayout` `us,ru`, `XkbOptions` `grp:alt_shift_toggle`).
- **Инициализация**: initramfs монтирует tmpfs поверх `/usr/lib/modules` и `/usr/lib/firmware` (объединяя initramfs и rootfs), поднимает USB‑gadget сеть `172.16.42.1` для отладки, затем `switch_root` в rootfs с ext4‑меткой `caihong-root`.

## Ограничения

- Камера не поддерживается полностью (нужны per‑unit ANR/IPE профили).
- Видеовыход через USB‑C (DP alt‑mode) не работает (нужна доработка `msm` DP + UCSI + DTS).
- Аппаратного RTC нет (время подтягивается по HTTP при загрузке).
- Спящий режим отключён.
- Зарядка одновременно с USB‑донглом — только через USB‑C хаб с PD‑входом; простой пассивный сплиттер «2 в 1» не подходит (порт переключает роль host/sink, USB‑шина перезагружается).
- Не обновляйте OTA после установки (anti‑rollback).

## Откат

- Вернуть Android‑загрузку: `fastboot flash boot_a <исходный boot_a.img>` (из Android `adb reboot bootloader`).
- Вернуть старый ESP: залить предыдущий `esp-native-dbg-*.img` тем же `dd`/`fastboot flash esp`.
- Вернуть GPT/userdata: исходные дампы GPT + `fastboot -w` (данные userdata будут потеряны).
- EDL не использовать.

## Ссылки

- `conasg/pad2-os` — UEFI Shelf, скрипты pad2 (`gpt-linux.py`, build‑*), blobs.
- `conasg/pad2-linux` — ядро 7.3 для caihong.
- `Invoker89/pad2-kali-build` — приватный CI: сборка ядра/модулей/initramfs/ESP и Kali rootfs.
