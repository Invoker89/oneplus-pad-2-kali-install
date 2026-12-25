# OnePlus Pad 2 पर Kali Linux — आसान गाइड

[![CI](https://github.com/Invoker89/oneplus-pad-2-kali-install/actions/workflows/pad2-kali-ci.yml/badge.svg)](https://github.com/Invoker89/oneplus-pad-2-kali-install/actions/workflows/pad2-kali-ci.yml)
[![License: GPL-2.0-only](https://img.shields.io/badge/license-GPL--2.0--only-blue.svg)](LICENSE)

> **लेखकत्व:** OnePlus Pad 2 के लिए Kali Linux का सारा पोर्टिंग और अनुकूलन (रिसर्च, कर्नेल और ड्राइवर पैच, CI बिल्ड, डीबगिंग और डॉक्युमेंटेशन) एक AI एजेंट ने किया है। रिपॉज़िटरी के मालिक ने टेस्टिंग के लिए डिवाइस दिया और पोर्टिंग का श्रेय नहीं लेते।

**भाषाएँ:** [Русский](README.md) · [English](README.en.md)

इस रिपॉज़िटरी में **सब कुछ एक जगह** है: गाइड, GitHub Actions बिल्ड फ़ाइलें, स्क्रिप्ट, पैच, कर्नेल कॉन्फ़िग और USB डोंगल के लिए फ़र्मवेयर। किसी दूसरी रिपॉज़िटरी में कुछ ढूँढने की ज़रूरत नहीं है।

> ⚠️ **सिर्फ़ OnePlus Pad 2 `OPD2403` (`caihong`, Snapdragon 8 Gen 3 / SM8650) के लिए।** Pad 2 Pro `OPD2413` (`erhai`) या दूसरे डिवाइस के लिए नहीं!
> सब कुछ आपकी अपनी ज़िम्मेदारी पर है। कभी भी OTA या बूट-चेन पार्टीशन (`xbl*`, `tz`, `abl`, `hyp`, `aop`, `uefi`, `devinfo`, `persist`, `modem*`) फ़्लैश न करें और EDL का इस्तेमाल न करें। इंस्टॉल के बाद OxygenOS OTA अपडेट न करें (anti-rollback)।

## इस रिपॉज़िटरी में क्या है

| फ़ोल्डर / फ़ाइल | इसमें क्या है |
| --- | --- |
| `.github/workflows/` | GitHub Actions बिल्ड। मुख्य workflow — **`pad2-kali-all`** (एक क्लिक में सब बनाता है) |
| `scripts/` | स्क्रिप्ट और पैच: rootfs सेटिंग्स, पैनल पैच, शांत बूट लॉग, मॉड्यूल बिल्ड आदि |
| `config/` | `usb-dongles.fragment`, डोंगल फ़र्मवेयर `config/firmware/` में, splash इमेज, Pad 2 Kali सेटिंग्स (`config/kali/`: Miracast, Onboard, polkit, Xfce panel) |
| `tools/` | `prepare-inputs.sh` — अपनी फ़ाइलें मैन्युअली तैयार करने का हेल्पर |
| `tests/` | ऑटोमैटिक टेस्ट (CI में चलते हैं) |
| `docs/` | विस्तृत गाइड (`FULL.ru.md`, `FULL.en.md`) और बिल्ड की जानकारी (`BUILD.ru.md`) |
| `LICENSE` | GPL-2.0-only लाइसेंस |

## आपको क्या मिलेगा

- अलग `linux` पार्टीशन पर नेटिव Kali Linux; Android (OxygenOS) अपने पार्टीशन पर वैसा ही रहता है।
- चालू करने पर **Shelf** मेन्यू दिखता है: **Kali** (डिफ़ॉल्ट) या **Android**, 15 सेकंड इंतज़ार करता है।
- काम करते हैं: डिस्प्ले और टच, Wi-Fi 7 (5 GHz), Bluetooth, ऑडियो, सेंसर, USB-C PD चार्जिंग, USB Wi-Fi डोंगल (Realtek 8192EU / 8812AU / 8821AU; 8821AU कॉम्बो में Bluetooth भी काम करता है)।
- Miracast to TV: desktop पर "Cast to TV (Miracast)" शॉर्टकट और panel पर आइकन; default max tested quality 1920x1080@30 और 4096 kbit/s. हमारे TV dongle पर picture में noticeable lag है — यह dongle की limitation है, उसकी firmware नहीं बदली जाती.
- Onboard on-screen keyboard tray में minimized शुरू होती है; Xfce panel restart के बाद guard उसे restart करता है ताकि tray icon गायब न हो.
- OnePlus Pad 2 Smart Keyboard (pogo pins + touchpad): keyboard aur touchpad dono kaam karte hain; ek ungli ka tap = left click, bottom-right corner tap = right click, do ungliyon se scroll; two/three-finger tap disabled hain (firmware KA026_A_1.5.2 patch + synaptics config image me baked).
- Pad 2 की सेटिंग्स `rootfs.img` में पहले से शामिल हैं: बूट पर 30 % ब्राइटनेस, डोंगल के स्थिर नाम (`wlanac`, `wlanac2`, `wlanusb`, बिल्ट-इन `wlan0`), rtw88 USB2 मोड, Wi-Fi powersave बंद, `us,ru` कीबोर्ड लेआउट और Alt+Shift स्विचिंग।

## आपको क्या चाहिए

- अनलॉक बूटलोडर वाला OnePlus Pad 2 `OPD2403` (`caihong`)।
- `adb`, `fastboot` और **USB 2.0** केबल/हब वाला कंप्यूटर (fastboot में USB 3 से ABL क्रैश हो सकता है)।
- GitHub अकाउंट (मुफ़्त)।
- अपना पूरा पार्टीशन/GPT बैकअप और अपने ठीक वही वर्शन का पूरा OxygenOS OTA (`conasg/pad2-os/docs/INSTALL.md`, सेक्शन 2; Android पर root ADB चाहिए)।

## स्टेप 1. बैकअप लें और OTA संभालकर रखें

जब टैबलेट Android में हो, तो `conasg/pad2-os/docs/INSTALL.md` (सेक्शन 2: `backup_partitions.sh`, `collect_inventory.sh`) के हिसाब से पूरा read-only बैकअप लें। आपको `pad2-backup/` फ़ोल्डर मिलेगा (`partitions/`, `gpt/`, `inventory/`)। इसे और अपने वर्शन का पूरा OxygenOS OTA कंप्यूटर पर संभालकर रखें।

फ़ोल्डर का आर्काइव बनाएँ:

```bash
tar -C /path/to -cf pad2-backup.tar pad2-backup
```

अगर फ़ाइल ~2 GiB से बड़ी है, तो उसे 2 GiB से छोटे हिस्सों में बाँटें:

```bash
split -b 1900M -d -a 2 pad2-backup.tar pad2-backup.tar.part-
```

## स्टेप 2. अपनी प्राइवेट कॉपी बनाएँ

1. इस रिपॉज़िटरी के पेज पर **Use this template → Create a new repository** पर क्लिक करें।
2. नाम लिखें, जैसे `my-pad2-kali`।
3. ज़रूर **Private** चुनें → **Create repository**।
4. कॉपी की सेटिंग्स में **Actions** चालू करें (*Settings → Actions → General → Allow all actions and reusable workflows*) और **Workflow permissions: Read and write permissions** चुनें।

सारी बिल्ड फ़ाइलें और स्क्रिप्ट कॉपी में पहले से मौजूद हैं — अलग से कुछ डाउनलोड करने की ज़रूरत नहीं। **अपने बैकअप कभी पब्लिक रिपॉज़िटरी में अपलोड न करें।**

## स्टेप 3. बिल्ड के लिए अपनी फ़ाइलें तैयार करें

1. अपनी प्राइवेट कॉपी में रिलीज़ बनाएँ: **Releases → Draft a new release**, टैग `pad2-artifacts`, फिर **Publish release**।
2. उस रिलीज़ में अपलोड करें:
   - `pad2-backup.tar` (या उसके `pad2-backup.tar.part-*` हिस्से);
   - अपनी **पब्लिक** SSH की `ssh-public-key.pub` नाम से:
     ```bash
     ssh-keygen -t ed25519 -f ~/.ssh/pad2_kali_ed25519
     # ~/.ssh/pad2_kali_ed25519.pub को ssh-public-key.pub के नाम से अपलोड करें
     ```
   - OTA: या तो `OTA.zip.part-*` हिस्सों में (`split -b 1900M -d -a 2 OTA.zip OTA.zip.part-`), या **OTA अपलोड न करें** — स्टेप 4 में सीधी लिंक दें (`oplus-ota resolve <link>` से मिलती है; साधारण `downloadCheck` लिंक काम नहीं करता — वह फ़ाइल नहीं देता)।

> मैन्युअल तरीका (वैकल्पिक): `conasg/pad2-os` का `extract-blobs.sh`, फिर
> `tools/prepare-inputs.sh --upload <pad2-backup> <blobs> ~/.ssh/pad2_kali_ed25519.pub <your-name>/my-pad2-kali`।
> जानकारी [docs/BUILD.ru.md](docs/BUILD.ru.md) में है।

## स्टेप 4. सब कुछ एक क्लिक में बनाएँ

1. **Actions → `pad2-kali-from-scratch` → Run workflow** → ब्रांच `main` → **Run workflow**।
2. सेटिंग्स:
   - `ota_url` — अगर OTA रिलीज़ में अपलोड नहीं है तो `OTA.zip` की सीधी लिंक डालें;
   - `ota_md5` — वैकल्पिक (डाउनलोड के बाद OTA.zip की MD5 जाँच);
   - `bt_bdaddr` — वैकल्पिक, अगर पता blobs में नहीं है (`AA:BB:CC:DD:EE:FF`);
   - बाकी डिफ़ॉल्ट रहने दें।
3. यह workflow पूरी चेन चलाता है: `pad2-kali-blobs-prepare` (blobs और GPT डंप बनाता है) → `pad2-kali-build` (rootfs, Shelf, GPT) → `pad2-kali-native-esp` (ESP)। पहली बार ~1–1.5 घंटे, बाद के रन तेज़ (कर्नेल कैश साझा है)। टैब बंद करके बाद में लौट सकते हैं।
4. हरा टिक दिखने पर फ़ाइलें **एक कमांड से** डाउनलोड करें (डाउनलोड + sha256 जाँच):
   ```bash
   bash tools/download-release.sh --repo <your-name>/my-pad2-kali
   ```
   या मैन्युअली (`SHA256SUMS` / `SHA256SUMS.native` से sha256 जाँचें):
   - **`rootfs.img`** — `pad2-artifacts` रिलीज़ से `rootfs.img.zst.part-*` हिस्से (अपने आप जुड़ते और verify होते हैं; मैन्युअली: `cat rootfs.img.zst.part-* > rootfs.img.zst && zstd -d rootfs.img.zst -o rootfs.img`);
   - **`esp-native-dbg.img`** — `pad2-artifacts` रिलीज़ से (`esp-native-dbg.img.xz` खोलें: `xz -d esp-native-dbg.img.xz`);
   - **`pad2-uefi-shelf-avb.img`**, **`sda-gpt-primary-new.img`**, **`sda-gpt-backup-new.img`** — `pad2-artifacts` रिलीज़ से।

> स्टेप-बाय-स्टेप विकल्प: पहले **Actions → `pad2-kali-blobs-prepare`**, फिर **Actions → `pad2-kali-all`**। छोटा "क्या कहाँ दबाएँ" नक्शा (रूसी में) [docs/CLICK-MAP.md](docs/CLICK-MAP.md) में है।

## स्टेप 5. टैबलेट फ़्लैश करें (संक्षेप में)

1. UEFI Shelf शेल (`telnet 172.16.42.1`) से नया GPT लिखें — सही कमांड `gpt-linux.py make` प्रिंट करता है (देखें [docs/FULL.en.md](docs/FULL.en.md), "Partition layout")।
2. fastboot में रीबूट करें और Kali फ़्लैश करें (USB 2.0 केबल/हब!):

```bash
fastboot getvar current-slot          # a होना चाहिए
fastboot flash linux rootfs.img
fastboot flash esp   esp-native-dbg.img
fastboot -w
```

3. एक बार Android बूट करें — पक्का करें कि OxygenOS शुरू होता है।
4. Shelf जाँचें और इंस्टॉल करें:

```bash
fastboot boot pad2-uefi-shelf-avb.img   # पहले टेस्ट: Kali/Android मेन्यू दिखे और Android बूट हो
fastboot flash boot_a pad2-uefi-shelf-avb.img
```

5. रीबूट करें, Shelf मेन्यू में **Kali** चुनें। लॉगिन `kali`, पासवर्ड `kali` (`passwd` से बदलें)। पार्टीशन बड़ा करें:

```bash
sudo resize2fs /dev/disk/by-partlabel/linux
```

जाँचें कि सब ठीक सेट है:

```bash
bash tools/post-install-check.sh
```

6. जब Android बूट करें, तो OTA अपडेट बंद करें:

```bash
adb shell settings put global ota_disable_automatic_update 1
adb shell pm suspend --user 0 com.oplus.romupdate
adb shell am force-stop com.oplus.ota
```

OxygenOS के सिस्टम अपडेट ऐप में "Download and install" न दबाएँ।

## अगर कुछ गड़बड़ हो जाए

- **`release not found` / `pad2-artifacts` से डाउनलोड नहीं हो रहा** — `pad2-artifacts` रिलीज़ बनाएँ और फ़ाइलें अपलोड करें (स्टेप 3)।
- **`pad2-kali-blobs-prepare`: `pad2-backup.tar` या OTA नहीं मिला** — आर्काइव/हिस्से और OTA अपलोड करें (या `ota_url` में डायरेक्ट लिंक दें)।
- **`sha256sum` फ़ेल** — आर्काइव/`pad2-blobs.tar` फिर से बनाकर अपलोड करें।
- **`ssh-public-key.pub` पब्लिक की नहीं लग रही** — सिर्फ़ `.pub` फ़ाइल चाहिए (प्राइवेट की नहीं)।
- **`Bluetooth address` नहीं है या गलत फ़ॉर्मैट** — `pad2-kali-all` चलाते समय `bt_bdaddr` दें।
- **`403` / Actions शुरू नहीं होते** — Actions चालू करें और *Workflow permissions: Read and write* चुनें।
- **टैबलेट adb/fastboot में नहीं दिखता** — USB 2.0 केबल/पोर्ट जाँचें, `adb devices` / `fastboot devices` देखें।
- **सब कुछ वापस लौटाना है** — [docs/FULL.en.md](docs/FULL.en.md) का "Rollback" सेक्शन देखें।

## बैकअप, reinstall से पहले reserve और Kali रीसेट

नया `rootfs.img` `linux` पार्टीशन में लिखने (reinstall) से पहले computer/USB stick पर reserve रखें:
- पुराने working images: `rootfs.img`, `esp-native-dbg.img`, `pad2-uefi-shelf-avb.img`, GPT dumps (`sda-gpt-primary-new.img`, `sda-gpt-backup-new.img`) और full partition backup (`pad2-backup/`);
- अपनी files और settings का archive:
  ```bash
  # tablet में Kali पर
  tar -C /home -czf /tmp/kali-home-$(date +%F).tar.gz kali
  sudo tar -C /etc -czf /tmp/kali-etc-$(date +%F).tar.gz X11/xorg.conf.d systemd/system polkit-1/rules.d 2>/dev/null || true
  scp /tmp/kali-home-*.tar.gz /tmp/kali-etc-*.tar.gz <user>@<pc>:/backup/
  ```
  (जो directory `/etc` में नहीं है उसे command से हटा दें; मकसद अपनी changes सुरक्षित रखना है). वही दो archives `sudo bash tools/backup-kali-userdata.sh` से भी बन जाते हैं.

- **Kali को साफ़ हालत में रीसेट करना:** साफ़ `rootfs.img` को `linux` पार्टीशन में फ़्लैश करें (`fastboot flash linux rootfs.img`) — Android और ESP को छुआ नहीं जाता; बूट के बाद `sudo resize2fs /dev/disk/by-partlabel/linux` चलाएँ। Kali रीसेट के लिए `fastboot -w` की ज़रूरत नहीं (वह Android डेटा मिटाता है)। नया image पसंद न आए तो पुराना `rootfs.img` (और ज़रूरत पर पुराना ESP) वापस फ़्लैश करें। जानकारी [docs/FULL.en.md](docs/FULL.en.md) में है।

## सीमाएँ

- कैमरा काम करती है — सीधे **7.3 कर्नल (`7.3.0-caihong`)** पर (7.4 कर्नल या अलग ESP की ज़रूरत नहीं)। CI बिल्ड `Osilvfe/linux` (`13eb708bbb65`) से कैमरा स्टैक (`camss`, BPS, ICP, `sc820cs`/`sc1320cs`/`gt9772` ड्राइवर) 7.3 में पोर्ट करता है; कैमरा मॉड्यूल `initramfs` के अंदर होते हैं, इसलिए बूट पर अपने आप लोड होते हैं। डेस्कटॉप पर **Camera** आइकन — फ़्रंट (`1632x1224`) / रियर (`2104x1560`) स्विच और रोटेशन बटन (डिफ़ॉल्ट **180°**)। libcamera पब्लिक `Osilvfe/libcamera` सोर्स से बनती है और फ़र्मवेयर पब्लिक `Osilvfe/caihong-linux-rootfs` से SHA-256 जाँच के साथ डाउनलोड होता है।
- **बूट स्प्लैश (Shelf मेनू के बाद):** Plymouth बंद है और X उसी VT1 (`minimum-vt=1`) पर चलता है; Kali स्प्लैश X के रूट और `xfdesktop` की पृष्ठभूमि में रहती है जब तक वॉलपेपर न आए — रियल डेस्कटॉप से पहले का दूसरा लंबा काला अंतराल गायब है। Xorg के पहले modeset से पहले अभी एक ~2.5–3.5 s का काला अंतराल रहता है (कर्नल `msm` / dual‑DSI DSC हैंडऑफ़ सीमा, userspace स्क्रिप्ट से नहीं हटता)। `pad2.dtb` से `/reserved-memory/splash_region` नोड न हटाएँ — वह `no-map` मेमोरी रिज़र्वेशन भी रखता है, जिसके बिना गर्म रीबूट विफल होता है। **Camera** ऐप में single-instance lock है (बार-बार क्लिक करने पर दूसरा कैप्चर खुलने के बजाय पुरानी विंडो सामने आती है)।
- **कई गर्म रीबूट के बाद स्क्रीन की बाईं ओर लकीरें या सफेद ब्लॉक दिखना:** यह पैनल के अंदरूनी DSC स्टेट का अटकना है (`full_init_on_inherit=0` पर पैनल पावर-साइकिल नहीं होता)। इसे रिफ्लैश या फ़ाइल बदले बिना ठीक करें: **पूरी तरह पावर ऑफ** करें (`Shelf` में `Shut down` या `sudo poweroff`), **10–15 स पूरी तरह बंद** रखें, फिर Power एक बार दबाएँ। UFS डिस्क की बाइंड (`sda`/`sdb`) बूट के साथ बदल सकती है — स्क्रिप्ट में सिर्फ़ लेबल `PAD2ESP` (`/dev/disk/by-label/PAD2ESP`) ही देखें।
- USB-C DisplayPort alt-mode काम नहीं करता।
- हार्डवेयर RTC नहीं है — समय बूट पर नेटवर्क से सिंक होता है।
- स्लीप बंद है; USB डोंगल के साथ चार्जिंग सिर्फ़ PD वाले USB-C हब से।
- Miracast to TV काम करता है, पर हमारे TV dongle पर noticeable lag है; quality settings (720p/1080p, 5 GHz) से यह नहीं जाता और public dongle firmware नहीं है — dongle को reflash नहीं करते. Wired USB-C to HDMI/DP (DP alt-mode) अभी काम नहीं करता.
- OxygenOS 16 में `com.oplus.ota` पैकेज बिना root बंद नहीं होता; OTA जितना संभव था बंद किए गए हैं — अपडेट मैन्युअली शुरू न करें।

## विस्तृत दस्तावेज़

- [docs/CLICK-MAP.md](docs/CLICK-MAP.md) — "क्या कहाँ दबाएँ" की छोटी नक्शा (रूसी)।
- [docs/FULL.ru.md](docs/FULL.ru.md) — पूरी गाइड (रूसी): लेआउट, इंस्टॉलेशन, ESP, 5 GHz Wi-Fi और डोंगल, OTA, सीमाएँ, रोलबैक, आम गलतियाँ।
- [docs/FULL.en.md](docs/FULL.en.md) — पूरी गाइड (अंग्रेज़ी)।
- [docs/BUILD.ru.md](docs/BUILD.ru.md) — बिल्ड की जानकारी: workflows, इनपुट फ़ाइलें, रिप्रोड्यूसिबिलिटी (रूसी)।
- [LICENSE](LICENSE) — GPL-2.0-only। आधार: `conasg/pad2-os` और `conasg/pad2-linux`।
