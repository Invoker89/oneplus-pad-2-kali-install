# Kali Linux на OnePlus Pad 2 — простая инструкция

[![CI](https://github.com/Invoker89/oneplus-pad-2-kali-install/actions/workflows/pad2-kali-ci.yml/badge.svg)](https://github.com/Invoker89/oneplus-pad-2-kali-install/actions/workflows/pad2-kali-ci.yml)
[![License: GPL-2.0-only](https://img.shields.io/badge/license-GPL--2.0--only-blue.svg)](LICENSE)

> **Авторство:** всё портирование и адаптация Kali Linux для OnePlus Pad 2 (исследование, патчи ядра и драйверов, CI‑сборка, отладка и документация) выполнены ИИ‑агентом. Владелец репозитория предоставил устройство для тестов и не присваивает себе авторство портирования.

**Языки:** [English](README.en.md) · [हिन्दी](README.hi.md)

В этом репозитории лежит **всё сразу**: инструкция, файлы сборки GitHub Actions, скрипты, патчи, конфиг и прошивки для USB‑донглов. Ничего искать по другим репозиториям не нужно.

> ⚠️ **Только для OnePlus Pad 2 `OPD2403` (`caihong`, Snapdragon 8 Gen 3 / SM8650).** Не подходит для Pad 2 Pro `OPD2413` (`erhai`) и других устройств!
> Всё делаешь на свой страх и риск. Никогда не прошивай OTA и разделы загрузочной цепочки (`xbl*`, `tz`, `abl`, `hyp`, `aop`, `uefi`, `devinfo`, `persist`, `modem*`), не используй EDL. После установки не ставь OTA OxygenOS (anti‑rollback).

## Что лежит в репозитории

| Папка / файл | Что там |
| --- | --- |
| `.github/workflows/` | Сборка в GitHub Actions. Главный workflow — **`pad2-kali-all`** (собирает всё одной кнопкой) |
| `scripts/` | Скрипты и патчи: настройки rootfs, патч панели, тихие логи, сборка модулей и т.д. |
| `config/` | `usb-dongles.fragment`, прошивки для донглов `config/firmware/`, картинка splash, настройки Kali для Pad 2 (`config/kali/`: Miracast, Onboard, polkit, панель Xfce) |
| `tools/` | `prepare-inputs.sh` — помощник для ручной подготовки своих файлов |
| `tests/` | Автотесты (запускаются в CI) |
| `docs/` | Подробная инструкция (`FULL.ru.md`, `FULL.en.md`) и детали сборки (`BUILD.ru.md`) |
| `LICENSE` | Лицензия GPL‑2.0-only |

## Что получится

- Нативная Kali Linux на отдельном разделе `linux`, Android (OxygenOS) остаётся на своих разделах.
- При включении появляется меню **Shelf**: **Kali** (по умолчанию) или **Android**, ждёт 15 секунд.
- Работают: экран и тач, Wi‑Fi 7 (5 ГГц), Bluetooth, звук, датчики, зарядка USB‑C PD, USB‑донглы Wi‑Fi (Realtek 8192EU / 8812AU / 8821AU, у комбо 8821AU ещё и Bluetooth).
- Miracast на ТВ: ярлык «Трансляция на ТВ (Miracast)» на рабочем столе и иконка на панели; по умолчанию максимальное проверенное качество 1920×1080@30 и 4096 кбит/с. На нашем ТВ‑донгле картинка заметно запаздывает — это ограничение донгла, его прошивка не трогается.
- Интерфейс Xfce сразу настроен как на планшете: масштаб 2×, DPI 110, старая панель с ярлыками, обои Kali, увеличенные кнопки темы и `QT_SCALE_FACTOR=2`; оригинальная клавиатура Smart Keyboard работает (в образ входит X-драйвер `libinput`).
- Экранная клавиатура Onboard запускается свёрнутой в трей; сторож перезапускает её после перезапуска панели Xfce, чтобы иконка не пропадала.
- Оригинальная клавиатура OnePlus Pad 2 Smart Keyboard (pogo-пины + тачпад): клавиатура и тачпад работают; один палец — курсор, одиночный тап — левый клик, тап в правом нижнем углу — правый клик, два пальца — прокрутка; двух/трёхпальцевые тапы отключены. Прошивка клавиатуры KA026_A_1.5.2 поддерживается патчем scripts/patch-pogo-touchpad.py, конфиг synaptics запечён в образ.
- Настройки Pad 2 уже запечены в `rootfs.img`: яркость 30 % при загрузке, стабильные имена донглов (`wlanac`, `wlanac2`, `wlanusb`, встроенный — `wlan0`), USB2‑режим rtw88, выключенный Wi‑Fi powersave, раскладка `us,ru` с переключением Alt+Shift.
- Камера работает **прямо на ядре 7.3 (`7.3.0-caihong`)** — отдельное ядро/ESP от 7.4 не нужно: в ядро 7.3 на этапе сборки CI переносится проверенный камерный стек от `Osilvfe/linux` (`13eb708bbb65`): `camss`/`CSIPHY`, BPS (`qcom-camera-icp-bps`), ICP (`qcom_camera_icp`) и драйверы сенсоров `sc820cs`/`sc1320cs`/`gt9772` (камерные модули попадают внутрь `initramfs`, поэтому загружаются автоматически). На рабочем столе один значок **Camera** — живое превью `libcamera 0.7.2+caihong` через GStreamer с кнопкой переключения фронтальной (SC820CS, `1632×1224`) и задней (SC1320CS, `2104×1560`) камер и кнопкой поворота (по умолчанию **180°**). Скрипт собирает libcamera из публичного исходника `Osilvfe/libcamera` (`b297636a`), а `CAMERA_ICP.mbn` и `bps-striping-*` скачиваются из публичного `Osilvfe/caihong-linux-rootfs` с проверкой SHA-256 — приватный `camera-stack.tar.gz` для камеры не нужен и в публичный репозиторий никакие блобы не коммитятся.
- Часовой пояс по умолчанию — `Europe/Moscow` (MSK, UTC+3); после перезагрузки панель автоматически переинициализируется, чтобы экран не оставался чёрным.
- Время при отсутствии сети восстанавливается через userspace RTC offset: PMK8550 `/dev/rtc0` читается только на чтение (по `docs/SAFETY.md`), смещение UTC хранится в `/var/lib/caihong-rtc/offset`.

## Что понадобится

- OnePlus Pad 2 `OPD2403` (`caihong`) с разблокированным загрузчиком.
- Компьютер с `adb`, `fastboot` и **USB‑2.0** кабелем/хабом (USB 3 в fastboot может ронять ABL).
- Аккаунт GitHub (бесплатно).
- Свой бэкап разделов/GPT и полный OTA OxygenOS ровно вашей версии (по инструкции `conasg/pad2-os/docs/INSTALL.md`, раздел 2; нужен root ADB на Android).

## Шаг 1. Сделай бэкап и сохрани OTA

Пока планшет в Android, сделай полный read-only бэкап по инструкции `conasg/pad2-os/docs/INSTALL.md` (раздел 2: `backup_partitions.sh`, `collect_inventory.sh`). У тебя появится папка `pad2-backup/` (в ней `partitions/`, `gpt/`, `inventory/`). Сохрани её и полный OTA OxygenOS вашей версии на компьютер.

Собери из папки архив:

```bash
tar -C /path/to -cf pad2-backup.tar pad2-backup
```

Если файл больше ~2 ГиБ, разбей на части до 2 ГиБ:

```bash
split -b 1900M -d -a 2 pad2-backup.tar pad2-backup.tar.part-
```

## Шаг 2. Сделай свою приватную копию

1. Нажми на странице этого репозитория **Use this template → Create a new repository**.
2. В поле имени введи, например, `my-pad2-kali`.
3. Обязательно выбери **Private** → **Create repository**.
4. В настройках копии включи **Actions** (*Settings → Actions → General → Allow all actions and reusable workflows*) и выбери **Workflow permissions: Read and write permissions**.

Все файлы сборки и скрипты уже внутри копии — отдельно ничего скачивать не надо. **Не загружай свои бэкапы в публичный репозиторий.**

## Шаг 3. Подготовь свои файлы для сборки

1. В своей приватной копии создай релиз: **Releases → Draft a new release**, тег `pad2-artifacts`, затем **Publish release**.
2. Загрузи в этот релиз:
   - `pad2-backup.tar` (или его части `pad2-backup.tar.part-*`);
   - свой **публичный** SSH‑ключ под именем `ssh-public-key.pub`:
     ```bash
     ssh-keygen -t ed25519 -f ~/.ssh/pad2_kali_ed25519
     # загрузи ~/.ssh/pad2_kali_ed25519.pub как ssh-public-key.pub
     ```
   - OTA: либо части `OTA.zip.part-*` (`split -b 1900M -d -a 2 OTA.zip OTA.zip.part-`), либо **не загружай OTA** — просто укажешь на него прямую ссылку в шаге 4 (её даёт команда `oplus-ota resolve <ссылка>`; обычная ссылка `downloadCheck` не подходит — она отдаёт не файл).

> Ручной путь (необязательно): `extract-blobs.sh` из `conasg/pad2-os`, затем
> `tools/prepare-inputs.sh --upload <pad2-backup> <blobs> ~/.ssh/pad2_kali_ed25519.pub <твой-ник>/my-pad2-kali`.
> Подробности — в [docs/BUILD.ru.md](docs/BUILD.ru.md).

## Шаг 4. Собери всё одной кнопкой

1. **Actions → `pad2-kali-from-scratch` → Run workflow** → ветка `main` → **Run workflow**.
2. Параметры:
   - `ota_url` — вставь прямую ссылку на `OTA.zip`, если не загружал OTA в релиз;
   - `ota_md5` — необязательно (MD5 OTA для проверки после скачивания);
   - `bt_bdaddr` — необязательно, если адрес не лежит в blob’ах (`AA:BB:CC:DD:EE:FF`);
   - остальное можно оставить по умолчанию.
3. Этот workflow сам выполнит всё по цепочке: `pad2-kali-blobs-prepare` (соберёт `pad2-blobs.tar` и GPT‑дампы) → `pad2-kali-build` (rootfs, Shelf, GPT) → `pad2-kali-native-esp` (ESP). Первый запуск идёт ~1–1,5 часа, потом быстрее (кэш ядра общий). Можно закрыть вкладку и вернуться позже.
4. Когда появится зелёная галочка, скачай файлы **одной командой** (сама скачает и проверит sha256):
   ```bash
   bash tools/download-release.sh --repo <твой-ник>/my-pad2-kali
   ```
   Или вручную (сверяя sha256 по `SHA256SUMS` / `SHA256SUMS.native`):
   - **`rootfs.img`** — части `rootfs.img.zst.part-*` из релиза `pad2-artifacts` (склеиваются и проверяются автоматически; вручную: `cat rootfs.img.zst.part-* > rootfs.img.zst && zstd -d rootfs.img.zst -o rootfs.img`);
   - **`esp-native-dbg.img`** — из релиза `pad2-artifacts` (распакуй `esp-native-dbg.img.xz`: `xz -d esp-native-dbg.img.xz`);
   - **`pad2-uefi-shelf-avb.img`**, **`sda-gpt-primary-new.img`**, **`sda-gpt-backup-new.img`** — из релиза `pad2-artifacts`.

> Если хочется по шагам: сначала **Actions → `pad2-kali-blobs-prepare`**, потом **Actions → `pad2-kali-all`**. Короткая карта «что где нажимать» — в [docs/CLICK-MAP.md](docs/CLICK-MAP.md).

## Шаг 5. Прошей планшет (коротко)

1. Запиши новый GPT из shell UEFI Shelf (`telnet 172.16.42.1`) — точные команды печатает `gpt-linux.py make` (см. [docs/FULL.ru.md](docs/FULL.ru.md), раздел «Разметка разделов»).
2. Перезагрузи в fastboot и прошей Kali (USB‑2.0 кабель/хаб!):

```bash
fastboot getvar current-slot          # должно быть a
fastboot flash linux rootfs.img
fastboot flash esp   esp-native-dbg.img
fastboot -w
```

3. Один раз загрузи Android — убедись, что OxygenOS стартует.
4. Проверь и установи Shelf:

```bash
fastboot boot pad2-uefi-shelf-avb.img   # сначала проверка: меню Kali/Android и Android грузится
fastboot flash boot_a pad2-uefi-shelf-avb.img
```

5. Перезагрузись, в меню Shelf выбери **Kali**. Логин `kali`, пароль `kali` (смени командой `passwd`). Расширь раздел:

```bash
sudo resize2fs /dev/disk/by-partlabel/linux
```

Проверь, что всё настроено правильно:

```bash
bash tools/post-install-check.sh
```

6. Когда загрузишь Android — отключи OTA:

```bash
adb shell settings put global ota_disable_automatic_update 1
adb shell pm suspend --user 0 com.oplus.romupdate
adb shell am force-stop com.oplus.ota
```

Не нажимай «Загрузить и установить» в приложении обновлений OxygenOS.

## Если что-то пошло не так

- **`release not found` / не удалось скачать из `pad2-artifacts`** — создай релиз `pad2-artifacts` и загрузи файлы (шаг 3).
- **`pad2-kali-blobs-prepare`: нет `pad2-backup.tar` или OTA** — загрузи архив/части и OTA (или укажи прямую ссылку в `ota_url`).
- **`sha256sum` не проходит** — пересобери архив/`pad2-blobs.tar` и загрузи заново.
- **`ssh-public-key.pub не похож на публичный ключ`** — нужен именно `.pub` (не приватный ключ).
- **`Bluetooth-адрес не задан или неверного формата`** — передай `bt_bdaddr` при запуске `pad2-kali-all`.
- **`403` / Actions не запускаются** — включи Actions и *Workflow permissions: Read and write*.
- **Планшет не виден в adb/fastboot** — проверь USB‑2.0 кабель/порт, `adb devices` / `fastboot devices`.
- **Нужно всё вернуть назад** — см. раздел «Откат» в [docs/FULL.ru.md](docs/FULL.ru.md).

## Бэкап, резерв перед переустановкой и сброс Kali

Перед переустановкой Kali (записью нового `rootfs.img` в раздел `linux`) обязательно оставьте себе резерв:
- старые рабочие образы: `rootfs.img`, `esp-native-dbg.img`, `pad2-uefi-shelf-avb.img`, дампы GPT (`sda-gpt-primary-new.img`, `sda-gpt-backup-new.img`) и полный бэкап разделов (`pad2-backup/`); храните их на компьютере/флешке, пока новый образ не проверен;
- архив пользовательских файлов и своих настроек:
  ```bash
  # на планшете в Kali
  tar -C /home -czf /tmp/kali-home-$(date +%F).tar.gz kali
  sudo tar -C /etc -czf /tmp/kali-etc-$(date +%F).tar.gz X11/xorg.conf.d systemd/system polkit-1/rules.d 2>/dev/null || true
  scp /tmp/kali-home-*.tar.gz /tmp/kali-etc-*.tar.gz <user>@<pc>:/backup/
  ```
  (если каких-то каталогов в `/etc` нет — просто уберите их из команды; главное сохранить свои правки). Ту же пару архивов с sha256 можно сделать готовым скриптом: `sudo bash tools/backup-kali-userdata.sh`.

- **Сброс Kali к чистому состоянию:** залей чистый `rootfs.img` в раздел `linux` (`fastboot flash linux rootfs.img`) — Android и ESP не трогаются, а после загрузки выполни `sudo resize2fs /dev/disk/by-partlabel/linux`. `fastboot -w` для сброса Kali не нужен (он стирает данные Android). Если новый образ не подошёл — верни старый `rootfs.img` (и при необходимости старый ESP). Подробнее — в [docs/FULL.ru.md](docs/FULL.ru.md).

## Ограничения

- Камера работает на ядре 7.3 с портированным из 7.4 стеком `camss`/BPS/ICP (проверено съёмкой на обеих камерах). При первом обновлении с версии, где камера была на ядре 7.4, важно прошить **обновлённый `esp-native-dbg.img`** из этой сборки: камерные модули теперь вшиты в его `initrd.gz` (initramfs при загрузке подменяет `/usr/lib/modules` своим списком из initrd). Не заменяйте `Image.efi`/`initrd.gz`/`pad2.dtb`/`cmdline.utf16` на ESP по отдельности без пересчёта манифеста `LINUX.BIN` (SHA-256 этих четырёх файлов) — Shelf отклонит загрузку с ошибкой `Compromised Data`.
- **Загрузочная заставка после меню Shelf:** Plymouth отключён, X работает на VT1 (`minimum-vt=1`), заставка держится на корне X и в фоне окна `xfdesktop` вплоть до обоев — второго длинного чёрного провала перед рабочим столом больше нет. Остаётся один чёрный интервал ~2,5–3,5 с на стыке `msm` ↔ первый modeset Xorg (ограничение передачи дисплея в драйвере ядра для dual‑DSI/DSC; скриптами userspace не убирается). Не удаляйте узел `/reserved-memory/splash_region` из `pad2.dtb` — он также держит резервирование `no-map` памяти, без которого планшет падает на тёплой перезагрузке. Приложение **Camera** защищено от двойного запуска (повторный клик поднимает существующее окно, а не открывает второй захват).
- **Полосы или белый прямоугольник на левой половине экрана после нескольких тёплых перезагрузок:** это зависшее внутреннее DSC‑состояние панели (при `full_init_on_inherit=0` панель питанием не перезапускается). Лечится без перепрошивок и правок файлов: **полное выключение питания** (`Shut down` в Shelf или `sudo poweroff`), пауза **10–15 с в погасшем состоянии**, затем одиночное нажатие Power. Буква UFS‑диска при этом может поменяться (`sda`/`sdb`) — в скриптах ориентируйтесь только на метку раздела `PAD2ESP` (`/dev/disk/by-label/PAD2ESP`).
- Видеовыход через USB‑C (DP alt‑mode) не работает.
- Аппаратный RTC PMK8550 доступен только на чтение; время offline восстанавливается userspace‑сервисом `caihong-rtc-offset` по сохранённому UTC‑смещению, а при наличии сети синхронизируется по NTP.
- Сон отключён; зарядка вместе с USB‑донглом — только через USB‑C хаб с PD.
- Miracast на ТВ работает, но на нашем ТВ‑донгле есть заметная задержка; качество (720p/1080p, 5 ГГц) её не убирает, публичной прошивки донгла нет — донгл не перепрошиваем. Проводной USB‑C → HDMI/DP (DP alt‑mode) пока не работает.
- Пакет `com.oplus.ota` в OxygenOS 16 без root не отключается; OTA отключены насколько возможно — не запускай обновление вручную.

## Подробные документы

- [docs/CLICK-MAP.md](docs/CLICK-MAP.md) — короткая карта «что где нажимать» в GitHub.
- [docs/FULL.ru.md](docs/FULL.ru.md) — полная инструкция: разметка, установка, ESP, Wi‑Fi 5 ГГц и донглы, OTA, ограничения, откат, частые ошибки.
- [docs/FULL.en.md](docs/FULL.en.md) — full guide in English.
- [docs/BUILD.ru.md](docs/BUILD.ru.md) — как устроена сборка, workflow, входные файлы, воспроизводимость.
- [LICENSE](LICENSE) — GPL‑2.0-only. Проект основан на `conasg/pad2-os`, `conasg/pad2-linux`, а также драйверах камеры из `Osilvfe/linux`, libcamera `Osilvfe/libcamera` и прошивках `Osilvfe/caihong-linux-rootfs`.
