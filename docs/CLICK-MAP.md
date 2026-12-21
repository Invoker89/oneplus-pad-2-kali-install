# Что где нажимать — короткая карта

```
GitHub (ваша ПРИВАТНАЯ копия репозитория)
│
├─ 1. Releases → Draft a new release
│      tag: pad2-artifacts  →  Publish release
│      Прикрепить: pad2-backup.tar (или .part-*), ssh-public-key.pub,
│                  OTA.zip.part-* (или ничего — тогда ссылка в ota_url)
│
├─ 2. Actions → pad2-kali-from-scratch → Run workflow
│      ota_url   = прямая ссылка на OTA.zip (oplus-ota resolve <ссылка>)
│      ota_md5   = необязательно (MD5 OTA.zip)
│      bt_bdaddr = необязательно (AA:BB:CC:DD:EE:FF)
│      → Run workflow
│
├─ 3. Ждать зелёную галочку (первый раз ~1–1.5 часа, потом быстрее)
│
├─ 4. Скачать файлы (или одной командой):
│      tools/download-release.sh --repo <ваш-ник>/my-pad2-kali --run-id <номер>
│
│      Actions → последний run → Artifacts → pad2-kali-arm64-<номер>
│        → pad2-os/out/rootfs/rootfs.img.zst  (распаковать: zstd -d ... -o rootfs.img)
│      Releases → pad2-artifacts:
│        → esp-native-dbg.img.xz               (распаковать: xz -d esp-native-dbg.img.xz)
│        → pad2-uefi-shelf-avb.img
│        → sda-gpt-primary-new.img, sda-gpt-backup-new.img
│        → SHA256SUMS, SHA256SUMS.native, esp-layout.json
│
└─ 5. Прошить планшет по шагу 5 в README / docs/FULL.ru.md
        После первой загрузки Kali:
          sudo bash tools/post-install-check.sh
```

## Где что лежит в GitHub

| Что нужно | Куда нажать |
| --- | --- |
| Создать свою копию | Кнопка **Use this template → Create a new repository** (выбрать **Private**) |
| Включить сборку | **Settings → Actions → General**: Allow all actions; **Workflow permissions: Read and write permissions** |
| Создать релиз | Вкладка **Releases → Draft a new release**; тег `pad2-artifacts` |
| Загрузить свои файлы | В том же релизе — блок «Attach binaries» (или `gh release upload`) |
| Запустить сборку | Вкладка **Actions → `pad2-kali-from-scratch` → Run workflow** |
| Скачать `rootfs.img` | **Actions → последний run → Artifacts** (`pad2-kali-arm64-<номер>`) |
| Скачать ESP и GPT | **Releases → `pad2-artifacts`** |
| Проверить планшет | В Kali: `sudo bash tools/post-install-check.sh` |

## Если хочется по шагам

- Только подготовить blob’ы: **Actions → `pad2-kali-blobs-prepare`**
- Только пересобрать образы (blob’ы уже готовы): **Actions → `pad2-kali-all`**
- Только ESP (после смены `bt_bdaddr` или `pad2-kali-layout`): **Actions → `pad2-kali-native-esp`**
- Изменить размер раздела `linux`: **Actions → `pad2-kali-layout`**, затем `pad2-kali-native-esp`


## После установки (на планшете)

- **Оригинальная клавиатура с тачпадом:** один палец — курсор; одиночный тап — левый клик; тап в правом нижнем углу тачпада — правый клик; два пальца — прокрутка; двух/трёхпальцевые тапы отключены.
- **Miracast:** ярлык «Трансляция на ТВ (Miracast)» на рабочем столе или иконка монитора на верхней панели → в окне Network Displays выбрать ТВ‑приёмник (P2P на 2.4 ГГц, планшет можно не отключать от 5 ГГц Wi‑Fi).
- **Onboard:** иконка экранной клавиатуры в трее; после `xfce4-panel --restart` её возвращает `systemctl --user restart onboard-panel-guard.service`.
- **Проверка:** `sudo bash tools/post-install-check.sh`.
