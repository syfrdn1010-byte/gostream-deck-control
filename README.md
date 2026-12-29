<p align="center">
  <img src="assets/images/app_logo.png" alt="OSEE GoStream Control Logo" width="128" />
</p>

# OSEE GoStream Control for Android

Aplikasi Android lengkap untuk mengontrol **seluruh fitur OSEE GoStream Deck / Duet / Duet 8 ISO** + **IP PTZ Camera Control** melalui koneksi jaringan lokal yang sama (**Wi-Fi / Ethernet LAN**), dirancang setara dengan aplikasi **OSEE GoStream Desktop Control Software**.

## Download APK Android (Siap Pasang)
- **[Download `gostream-control-v1.1.0.apk` (53,1 MB)](https://github.com/syfrdn1010-byte/gostream-deck-control/raw/main/releases/gostream-control-v1.1.0.apk)**
- SHA-256: `7ffb2058ed682397763834f75588a0563a314adaef25ed75dd0e6fb109d2e49e`

## Protokol Jaringan Resmi yang Didukung
- **Control & Full State Sync**: TCP Port **`19010`** menggunakan framing biner resmi OSEE (`0xEB 0xA6 0x00` + `uint16 LE length` + UTF-8 JSON `get`/`set`/`pus` + `CRC-16/MODBUS`).
- **Auto-Discovery Jaringan**:
  1. Native Android **NSD / mDNS / Bonjour** (`_oseectrl._tcp.`).
  2. **Fast Subnet Scanner** port `19010` otomatis pada subnet Wi-Fi aktif.
  3. Input IP manual + riwayat perangkat tersimpan + Auto-Reconnect.
- **Wireless Camera Tally**: TCP State + UDP Tally Port **`19018` (Send) / `19019` (Read)** (`pgmTally` & `pvwTally`).
- **IP PTZ Camera Control**: **Sony VISCA over IP** (UDP `52381`), **VISCA Raw UDP** (`1259`), **VISCA Raw TCP** (`5678`), **ONVIF Profile S (SOAP)**, dan **HTTP CGI** (`/cgi-bin/ptzctrl.cgi`), lengkap dengan **ONVIF WS-Discovery + VISCA TCP LAN Scanner**.
- **Hardware Simulator Bawaan**: Mode simulasi penuh `GoStream Deck (4 HDMI)` & `GoStream Duet 8 ISO` + simulasi gerak PTZ untuk latihan produksi tanpa perangkat fisik.

## Daftar Fitur (Setara Aplikasi Desktop OSEE GoStream)
1. **Switcher / Mix Effect (M/E)**:
   - Program Bus (**PGM**) & Preview Bus (**PVW**) (`IN 1–4/8`, `AUX`, `S/SRC`, `MP 1`, `MP 2`, `COL 1`, `COL 2`, `BARS`, `BLK`).
   - **Next Transition** (`BKGD`, `KEY 1`, `DSK 1` Tie) + `KEY ON AIR`, `DSK ON AIR`, `S/SRC`.
   - **Transition Control**: `CUT`, `AUTO`, **T-Bar Fader interaktif**, `PREV` (Transition Preview), dan **FTB (Fade to Black)** + Rate + AFV.
   - **Transition Styles**: `MIX`, `DIP` (Dip Fill Source), `WIPE` (18 Wipe Patterns, Normal/Inverse, Softness, Symmetry, Border, X/Y Position).
2. **IP PTZ Camera Control (Terintegrasi Bus Switcher)**:
   - Hingga **7 slot kamera PTZ** yang dapat dipasangkan ke input switcher (`IN 1–4`, `AUX`), lengkap dengan indikator Tally **PGM Merah / PVW Hijau** dan mode **Follow PVW / Follow PGM** otomatis.
   - **2D Virtual Proportional Joystick** + **8-Way D-Pad** + **Home**, tombol **Zoom Tele/Wide**, **Focus Auto/Manual/One-Push AF/Near/Far**, serta slider kecepatan Pan/Tilt/Zoom.
   - **12 Preset per Kamera** (ketuk untuk Recall, Save Mode untuk simpan posisi, tekan lama untuk ubah nama/hapus), kontrol **White Balance**, **Exposure**, **Backlight**, **Power**, **OSD Menu**, serta tombol cepat **PVW / CUT / AUTO** langsung dari tab PTZ.
3. **Upstream Keyers (USK) & Downstream Keyers (DSK)**:
   - **PIP (Picture-in-Picture)** dengan kanvas sentuh 16:9 drag-and-drop, preset sudut, ukuran, border HSL, dan crop/mask.
   - **Chroma Key** (Green/Blue screen sample cursor X/Y, Foreground, Background, Key Edge, Flying resize).
   - **Luma Key** & **Pattern Key** (Pre-multiplied alpha, Clip, Gain, Invert, 18 bentuk pattern).
   - **DSK** untuk Lower-Thirds & Logo (`MP 1/2` Fill + Key, Clip, Gain, Pre-multiplied, Invert, Mask).
3. **SuperSource (MultiSource)**:
   - 6 gaya tata letak OSEE Desktop, sumber Window 1–2/4, Background Fill, offset vertikal, Crop L/R/T/B, dan Border HSL.
4. **Media Players & SD/SSD Video Playback**:
   - **32 Still Image Pool** untuk `MP 1` & `MP 2`.
   - **AUX Video Player** (`Play`, `Pause`, `Stop`, pemilihan file SD Card, `Repeat/Loop`, Group Mode, OSD Progress Bar).
   - **Color Generators** (`Color 1` & `Color 2` HSL).
5. **Audio Mixing Console & Podcast Auto-Switching**:
   - Fader vertikal per kanal (`MIC 1`, `MIC 2`, `IN 1–4/8`, `AUX`, `PGM Master`) dengan **Live Stereo VU Meter**.
   - Mode `ON`, `OFF`, dan **`AFV` (Audio Follow Video)**.
   - Konfigurasi input `Mic / Mic + 48V Phantom / Line`, Analog Gain, **Audio Sync Delay (0–500 ms)**, Pan, `HPF (Low Cut)`, `Noise Gate`, `Compressor`, `EQ`, `PGM Limiter`, dan `Headphone Monitor`.
   - **Auto Switching** berbasis suara (Podcast Host A / Guest B / A+B Wide Shot, Threshold dB, Kecepatan & Prioritas).
6. **Multi-Platform Live Streaming & ISO Recording**:
   - **3 Tujuan RTMP/RTMPS Simultan** (YouTube, Facebook, Twitch, TikTok, Restream, Custom RTMP) + Stream Key + Kualitas Bitrate + Master `GO LIVE`.
   - **SD / USB SSD Recording** (`PGM` & `ISO Multi-Channel`, `H.264` / `H.265`, sisa kapasitas & durasi).
7. **100-Slot Macro Engine**:
   - Jalankan, hentikan, **rekam Macro langsung dari Android**, sisipkan jeda (`Macro Sleep 50–10000 ms`), ubah nama, atau hapus.
8. **System, Output Routing, NDI|HX & Wireless Tally Light**:
   - Routing output `HDMI Out 1`, `HDMI Out 2`, `USB-C Webcam (UVC)`, dan `AUX`.
   - Format sistem `1080p24/25/30/50/60` & **Vertical Mode (`1080x1920`)**, Color Space, Multiview Swap/Safe Marker/Audio Meter, Custom UMD Labels, NDI|HX Connect.
   - **Layar Penuh Wireless Camera Tally Light** untuk kameramen + **Live Binary Protocol Console**.

## Screenshot Aplikasi

### 1. Switcher / Mix Effect (M/E) & T-Bar Control
![Switcher Tablet Landscape](docs/screenshots/01_switcher_tablet.png)

### 2. IP PTZ Camera Control (VISCA IP • ONVIF • HTTP CGI)
![PTZ Control Tablet Landscape](docs/screenshots/02_ptz_control_tablet.png)

### 3. Keyers (USK/DSK), SuperSource, Media & Color Generators
![Keyers & SuperSource Tablet Landscape](docs/screenshots/03_keyers_supersource_tablet.png)

### 4. Audio Mixing Console & Podcast Auto-Switching
![Audio Mixing Console Tablet Landscape](docs/screenshots/04_audio_mixer_tablet.png)

### 5. Multi-Platform RTMP Live Streaming & SD/SSD Recording
![Live Streaming & Recording Tablet Landscape](docs/screenshots/05_live_record_tablet.png)

### 6. 100-Slot Macro Engine
![Macro Engine Tablet Landscape](docs/screenshots/06_macros_tablet.png)

### 7. System Settings, Output Routing, NDI|HX & Wireless Tally Light
![Settings & Wireless Tally Tablet Landscape](docs/screenshots/07_settings_tally_tablet.png)

### 8. Tampilan Ponsel Android (Portrait)
| Switcher (Mobile) | PTZ Control (Mobile) |
| :---: | :---: |
| ![Switcher di Ponsel Android](docs/screenshots/08_switcher_phone.png) | ![PTZ Control di Ponsel Android](docs/screenshots/09_ptz_control_phone.png) |

## Cara Build APK Android
```bash
flutter pub get
flutter test
flutter build apk --release
```
File APK hasil build tersedia di:
`build/app/outputs/flutter-apk/app-release.apk`
