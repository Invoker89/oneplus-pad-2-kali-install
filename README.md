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
| `config/` | `usb-dongles.fragment`, прошивки для донглов `config/firmware/`, картинка splash |
| `tools/` | `prepare-inputs.sh` — помощник для ручной подготовки своих файлов |
| `tests/` | Автотесты (запускаются в CI) |
| `docs/` | Подробная инструкция (`FULL.ru.md`, `FULL.en.md`) и детали сборки (`BUILD.ru.md`) |
| `LICENSE` | Лицензия GPL‑2.0-only |

## Что получится

- Нативная Kali Linux на отдельном разделе `linux`, Android (OxygenOS) остаётся на своих разделах.
- При включении появляется меню **Shelf**: **Kali** (по умолчанию) или **Android**, ждёт 15 секунд.
- Работают: экран и тач, Wi‑Fi 7 (5 ГГц), Bluetooth, звук, датчики, зарядка USB‑C PD, USB‑донглы Wi‑Fi (Realtek 8192EU / 8812AU / 8821AU, у комбо 8821AU ещё и Bluetooth).
- Настройки Pad 2 уже запечены в `rootfs.img`: яркость 70 % при загрузке, стабильные имена донглов (`wlanac`, `wlanac2`, `wlanusb`, встроенный — `wlan0`), USB2‑режим rtw88, выключенный Wi‑Fi powersave, раскладка `us,ru` с переключением Alt+Shift.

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
2. Загрузи в этот релиз `pad2-backup.tar` (или его части `pad2-backup.tar.part-*`). OTA можно не загружать, если укажешь на него прямую ссылку (см. ниже), либо загрузи его частями `OTA.zip.part-*` (`split -b 1900M -d -a 2 OTA.zip OTA.zip.part-`).
3. Открой **Actions → `pad2-kali-blobs-prepare` → Run workflow**:
   - если OTA не загружен в релиз, вставь в поле `ota_url` **прямую ссылку на OTA.zip** (например, полученную командой `oplus-ota resolve <ссылка>`; обычная ссылка `downloadCheck` не подходит — она отдаёт не файл);
   - остальные параметры оставь по умолчанию и нажми **Run workflow**.
   Workflow сам проверит бэкап, соберёт `pad2-blobs.tar` + `.sha256`, вытащит `sda-gpt-primary.img` и `sda-gpt-backup.img` и положит всё в релиз `pad2-artifacts`.
4. Сделай SSH‑ключ и загрузи в релиз **только публичную часть** под именем `ssh-public-key.pub`:

```bash
ssh-keygen -t ed25519 -f ~/.ssh/pad2_kali_ed25519
# загрузи файл ~/.ssh/pad2_kali_ed25519.pub как ssh-public-key.pub
```

> Ручной путь (если не хочется использовать workflow): `extract-blobs.sh` из `conasg/pad2-os`, затем
> `tools/prepare-inputs.sh --upload <pad2-backup> <blobs> ~/.ssh/pad2_kali_ed25519.pub <твой-ник>/my-pad2-kali`.
> Подробности — в [docs/BUILD.ru.md](docs/BUILD.ru.md).

## Шаг 4. Собери образы одной кнопкой

1. **Actions → `pad2-kali-all` → Run workflow** → ветка `main` → **Run workflow**.
2. Параметры можно оставить по умолчанию. Если workflow попросит Bluetooth‑адрес (`bt_bdaddr`), укажи его в формате `AA:BB:CC:DD:EE:FF` (можно также добавить `unit/bt_bdaddr` в blob’ы).
3. Первый запуск идёт ~1–1,5 часа (собирается ядро ~45–50 минут), потом будет быстрее. Можно закрыть вкладку и вернуться позже.
4. Когда появится зелёная галочка, скачай файлы и сверь sha256 по `SHA256SUMS` / `SHA256SUMS.native`:
   - **`rootfs.img`** — из артефакта `pad2-kali-arm64-<номер>` (распакуй `rootfs.img.zst`: `zstd -d rootfs.img.zst -o rootfs.img`);
   - **`esp-native-dbg.img`** — из релиза `pad2-artifacts` (распакуй `esp-native-dbg.img.xz`: `xz -d esp-native-dbg.img.xz`);
   - **`pad2-uefi-shelf-avb.img`**, **`sda-gpt-primary-new.img`**, **`sda-gpt-backup-new.img`** — из релиза `pad2-artifacts`.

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

## Бэкап и сброс Kali

- **Бэкап `/home/kali`:** `tar -C /home -czf /tmp/kali-home-$(date +%F).tar.gz kali`, скопируй архив на компьютер.
- **Сброс Kali к чистому состоянию:** залей чистый `rootfs.img` в раздел `linux` (`fastboot flash linux rootfs.img`) — Android и ESP не трогаются, а после загрузки выполни `sudo resize2fs /dev/disk/by-partlabel/linux`. `fastboot -w` для сброса Kali не нужен (он стирает данные Android). Подробнее — в [docs/FULL.ru.md](docs/FULL.ru.md).

## Ограничения

- Камера не настроена (нужны per‑unit профили из вашего OTA; по умолчанию `build_camera=false`).
- Видеовыход через USB‑C (DP alt‑mode) не работает.
- Аппаратного RTC нет — время синхронизируется по сети при загрузке.
- Сон отключён; зарядка вместе с USB‑донглом — только через USB‑C хаб с PD.
- Пакет `com.oplus.ota` в OxygenOS 16 без root не отключается; OTA отключены насколько возможно — не запускай обновление вручную.

## Подробные документы

- [docs/FULL.ru.md](docs/FULL.ru.md) — полная инструкция: разметка, установка, ESP, Wi‑Fi 5 ГГц и донглы, OTA, ограничения, откат, частые ошибки.
- [docs/FULL.en.md](docs/FULL.en.md) — full guide in English.
- [docs/BUILD.ru.md](docs/BUILD.ru.md) — как устроена сборка, workflow, входные файлы, воспроизводимость.
- [LICENSE](LICENSE) — GPL‑2.0-only. Проект основан на `conasg/pad2-os` и `conasg/pad2-linux`.
