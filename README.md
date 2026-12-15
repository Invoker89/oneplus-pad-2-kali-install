# Установка Kali Linux на планшет OnePlus Pad 2

Пошаговая инструкция по установке нативной Kali Linux (`kali-rolling`, arm64) на OnePlus Pad 2 (OPD2403, кодовое имя `caihong`, Snapdragon 8 Gen 3 / SM8650) с сохранением Android (OxygenOS) и выбором ОС при загрузке.

> **Только для OPD2403 (`caihong`).** Не подходит для OnePlus Pad 2 Pro (`OPD2413`, `erhai`) и других устройств.
> Все действия — на ваш риск. Никогда не прошивайте OTA/образы загрузочной цепочки (`xbl*`, `tz`, `abl`, `hyp`, `aop`, `uefi`, `devinfo`, `persist`, `modem*`) и не используйте EDL: возможен необратимый откат/окирпичивание.

## Что получится

- Kali Linux работает нативно (без proot/termux) на отдельном разделе `linux` (ext4, метка `caihong-root`), со своим ядром `7.3.0-caihong` (форк `pad2-linux`) и initramfs на отдельном разделе `esp` (FAT32, 512 МиБ).
- Android остаётся на своих разделах (`boot_b`, `userdata` и т.д.) без изменений.
- При загрузке показывается меню UEFI Shelf (`boot_a`): **Kali** (по умолчанию) или **Android**. Меню ждёт 15 секунд.
- В Kali работают: дисплей и тач, встроенный Wi‑Fi 7 (ath12k, 5 ГГц), Bluetooth, звук, датчики, зарядка через USB‑C (PD), USB‑донглы Wi‑Fi (Realtek 8192EU/8812AU/8821AU; у 8821AU работает и Bluetooth‑часть) через встроенные драйверы ядра.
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
3. патч `scripts/patch-kernel-logs.py` (тихие логи загрузки) и прошивки в initramfs (`config/firmware/…`: rtl8192eu, rtw88/8812a, 8821a, rtl_bt/8821a);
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

- **Панель** (`scripts/patch-nt36532.py`): панель, оставленная загрузчиком включённой, переинициализируется power‑cycle'ом в `prepare()` (иначе шум/полосы). Параметр `full_init_on_inherit=1`.
- **Яркость**: после перезагрузки `systemd-backlight` мог восстановить минимальный шаг (409/2047, «чёрный экран»). Решение: замаскировать `systemd-backlight@backlight:ktz8866-backlight.service` и выставлять 70 % (1432) при загрузке сервисом `brightness-init.service`.
- **Тихие логи загрузки** (`scripts/patch-kernel-logs.py`): `splash: timing engines did not stop…`, `bootloader display NOT stopped`, одиночная `dsi_err_worker status=4` (FIFO) переводятся в debug; `unbalanced disables for vsn_5p5` — балансировкой `regulator_bulk_enable`/`disable` в патче панели.
- **Wi‑Fi USB‑донглы**: в конфиг ядра добавлены `RTL8XXXU`, `RTW88_8812AU`, `RTW88_8821AU` (`config/usb-dongles.fragment`), прошивки — в initramfs (`config/firmware/`). Итог:
  - `0bda:818b` (RTL8192EU) → `rtl8xxxu` → `wlanusb`;
  - `2604:0012` (Tenda U12, RTL8812AU) → `rtw88_8812au` → `wlanac`, с `options rtw88_usb switch_usb_mode=0` (`/etc/modprobe.d/rtw88-usb-usb2.conf`) — на USB3‑шине планшета свисток нестабилен, в USB2 работает;
  - `0bda:0823` (RTL8821AU combo) → `rtw88_8821au` → `wlanac2`; его Bluetooth‑часть (RTL8821A) → `btrtl`: в `config/firmware/rtl_bt/` кладутся `rtl8821a_fw.bin` и `rtl8821a_config.bin` (из `firmware-realtek`), после чего в `bluetoothctl list` рядом со встроенным QCA появляется второй контроллер Realtek.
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
- Не обновляйте OTA после установки (anti‑rollback) — см. раздел «Отключение OTA‑обновлений OxygenOS».

## Откат

- Вернуть Android‑загрузку: `fastboot flash boot_a <исходный boot_a.img>` (из Android `adb reboot bootloader`).
- Вернуть старый ESP: залить предыдущий `esp-native-dbg-*.img` тем же `dd`/`fastboot flash esp`.
- Вернуть GPT/userdata: исходные дампы GPT + `fastboot -w` (данные userdata будут потеряны).
- EDL не использовать.

## Ссылки

- `conasg/pad2-os` — UEFI Shelf, скрипты pad2 (`gpt-linux.py`, build‑*), blobs.
- `conasg/pad2-linux` — ядро 7.3 для caihong.
- `Invoker89/pad2-kali-build` — приватный CI: сборка ядра/модулей/initramfs/ESP и Kali rootfs.
