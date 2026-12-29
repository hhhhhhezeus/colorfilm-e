# ColorFilm E

**English** · [简体中文](README.md)

![iOS 17+](https://img.shields.io/badge/iOS-17.0%2B-1C1C1E?logo=apple)
![Swift 5.9+](https://img.shields.io/badge/Swift-5.9%2B-F05138?logo=swift&logoColor=white)
![Metal 81λ](https://img.shields.io/badge/Engine-Metal%2081%CE%BB%20Spectral-E9B143)
![License GPL-3.0](https://img.shields.io/badge/Code-GPL--3.0-blue)
![Profiles CC BY-SA 4.0](https://img.shields.io/badge/Profiles-CC%20BY--SA%204.0-4F9970)

A native **iPhone** analog photography studio combining a **hardware-grade light meter, an 81-wavelength (`81λ`) spectral film camera, an XDR HDR light table, a physical darkroom, and a film journal**. Built with **SwiftUI + AVFoundation + Metal / CoreImage**, paired with a zero-dependency browser prototype (`preview/`).

## iPhone screenshots

<p align="center">
  <img width="23%" src="docs/screenshots/light-meter.png" alt="Light meter" />
  <img width="23%" src="docs/screenshots/light-table.png" alt="Light table" />
  <img width="23%" src="docs/screenshots/darkroom.png" alt="Physical darkroom" />
  <img width="23%" src="docs/screenshots/film-journal.png" alt="Film journal" />
</p>
<p align="center"><sub>Light meter · Light table · Darkroom · Film journal</sub></p>

<p align="center">
  <img width="90%" src="docs/screenshots/landscape-camera.png" alt="Landscape film camera" />
</p>
<p align="center"><sub>Landscape film camera</sub></p>

**[Download the latest IPA and read the installation guide](https://github.com/hhhhhhezeus/colorfilm-e/releases/latest)**

---

## 81λ Spectral Film Pipeline & Upstream Attribution

**ColorFilm E** is **not** a static 3D LUT filter app. It runs a physically based **81-wavelength continuous spectral simulation (`380 nm – 780 nm`, `5 nm` step)** directly on the **Metal GPU**:

- **Core film pipeline & measured profiles:** Ported and adapted from [**`spektrafilm`**](https://github.com/andreavolpato/spektrafilm) by **Andrea Volpato** (engine code licensed **GPL-3.0**; measured film/paper spectral profiles licensed **CC BY-SA 4.0**).
- **Light table strip geometry & factory edge imprints:** Adapted from [**`SpektraLab`**](https://github.com/JamesQiu2005/SpektraLab) by **Hanze Qiu (`JamesQiu2005`)** (**GPL-3.0**).
- **Non-affiliation:** ColorFilm E is an independent open-source project and is unaffiliated with or endorsed by `spektrafilm`, `SpektraLab`, or any camera/film manufacturer.

```text
Linear RGB
  → Hanatos 81λ spectral upsampling (with UV / IR filter windows)
  → Film tri-layer spectral sensitivity integration
  → Optical diffusion / multi-octave halation & scatter
  → H&D sensitometric density curves & DIR coupler inhibition
  → Stochastic silver-halide grain & dye clouds (scaled to 36–120mm format)
  → 81λ enlarger optical print onto photo paper (optional direct scan / slide bypass)
  → 81λ viewing illuminant & CIE XYZ integration → CAM16-UCS gamut compression
  → sRGB / XDR HDR output
```

See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for complete attributions, profile changelog references, and audio credits.

---

## Workspaces

1. **Light Meter**
   - Aperture-priority & shutter-priority modes with a tactile 1/3-stop knurled dial and unlockable ISO.
   - Matrix (5×5 log-weighted), Center-Weighted (60/40), draggable Spot (3%), and Highlight-Weighted (97th percentile) metering.
   - Zone 0–X ruler with A/B dual-spot contrast, equivalent exposure strip, optical depth-of-field & hyperfocal scale, reciprocity curves with OLED red-safelight bulb timer, camera body limits, filter compensation, sensor calibration (±2 EV), Kelvin/tint, 64-bin histogram, zebra, false color (IRE), rangefinder framelines, and automatic roll archiving with CSV / Markdown / ExifTool script export.
   - One-tap handoff straight to the Film Camera.

2. **Film Camera**
   - **18 measured `81λ` film stocks**: C-41 color negatives (Portra, Gold, Ultramax, Ektar, Pro 400H, C200, X-TRA 400), ECN-2 cinema stocks (Vision3 50D/250D/200T/500T with signature red halation), and E-6 / K-14 slide films (Provia 100F, Velvia 100, Ektachrome E100, Kodachrome 64).
   - **6 classic formats** (`135`, `645`, `6×6`, `6×7`, `4×5`, `XPan`) that automatically orient to maximize sensor coverage in both portrait and landscape (with manual flip override) and scale physical grain size (`36–120mm`).
   - Draggable `-2.0` to `+2.0 EV` hardware exposure bias ruler, PRO manual controls (WB / Shutter / ISO / variable aperture where supported), shadow-preserving direct Xenon flash pipeline with TTL pre-flash compatibility, 5 real recorded shutter & film-wind audio sets, GPU film edges (`KS-1870` / `BH-1866` perforations & factory edge prints), quartz LED date back, hardware volume / Camera Control shutter trigger, and a non-blocking background developing queue.

3. **Light Table**
   - Anodized graphite LED box with 5-step dimming, 3 color temperatures (`3200K / 5000K / 6500K`), and automatic XDR HDR highlight backlight (`SDR / Natural HDR / Vivid HDR`).
   - Smooth negative ↔ de-masked developing transitions, high-contrast factory edge lettering, `4× / 8× / 12×` optical inspection loupe (works over both the full strip board and single frames), filtering/sorting, and contact sheet export.

4. **Darkroom**
   - Full `81λ` print/scan controls: enlarger print vs. direct scan vs. B&W silver gelatin, push/pull (`-1` to `+2`), spectral filter corrections, enlarger Y/M balance, silver-halide grain (enhanced tactile 135 default), multi-octave halation, diffusion filters, and DIR couplers.
   - PRO 48-bin RGB+luma histogram, draggable split-curtain comparison, reusable Formula Library, swipe-right journal cards, and multi-select batch actions with prominent **Select All / Deselect All**.

5. **Studio Profile**
   - Activity calendar heatmap, frame/roll/meter/pick counters, top-used stock breakdown, daily photography wisdom, 3 themes, modular Bento tab recomposition transitions, and built-in holiday launch Easter eggs.

---

## Project Layout

```text
colorfilm-e/
├── LICENSE                         # GNU GPL v3.0 full text
├── THIRD_PARTY_NOTICES.md          # Upstream engine, profiles, math & audio credits
├── CONTRIBUTING.md                 # Contributor guide
├── CHANGELOG.md                    # Release notes
├── README.md / README_EN.md        # Chinese / English documentation
├── .github/                        # Issue & PR templates
├── preview/                        # Zero-dependency browser light-meter prototype
└── ios/                            # Native iOS SwiftUI + AVFoundation + Metal project
    ├── project.yml                 # XcodeGen spec (iOS 17+, scheme: ColorFilm E)
    ├── Package.swift               # SwiftPM core package (standalone swift test)
    ├── setup-mac.sh                # Runs swift test & generates LumaMeter.xcodeproj
    ├── build-ipa.sh                # Builds unsigned arm64 Release IPA + SHA-256
    ├── LumaMeter/                  # Models, Engine, Views, Spektra, Audio, Assets
    └── Tests/                      # Unit tests (42 passing)
```

---

## Getting Started

### Install via IPA (No Mac Required · Free Apple ID)

Download `ColorFilm-E-v1.0.0.ipa` and its `.sha256` checksum from [**GitHub Releases (Latest)**](https://github.com/hhhhhhezeus/colorfilm-e/releases/latest) (unsigned **iOS 17.0+** `arm64` device build — not a simulator build):

1. Install [**Sideloadly**](https://sideloadly.io) on Windows or macOS (Windows users: install the direct Apple web versions of **iTunes** and **iCloud**, not the Microsoft Store versions).
2. Connect your iPhone via USB, drag `ColorFilm-E-v*.ipa` into Sideloadly, enter your free Apple ID, and click **Start** to sign and install (first setup takes ~5–15 minutes).
3. On your iPhone:
   - Enable **Settings → Privacy & Security → Developer Mode** (reboot when prompted).
   - Trust your developer certificate under **Settings → General → VPN & Device Management**.
   - Launch **ColorFilm E** and grant Camera & Photos permissions.
4. Free Apple ID signatures expire every 7 days (up to 3 sideloaded apps per account). Sideloadly supports automatic background Wi-Fi refresh; **AltStore** and **SideStore** also work.

Optional checksum verification:

```bash
# macOS / Linux
shasum -a 256 -c ColorFilm-E-v1.0.0.ipa.sha256
```

```powershell
# Windows PowerShell
Get-FileHash .\ColorFilm-E-v1.0.0.ipa -Algorithm SHA256
```

### Run Core Unit Tests (SwiftPM)

```bash
cd ios
swift test
```

### Build & Run on iPhone (macOS + Xcode 16+)

```bash
bash ios/setup-mac.sh --install
open ios/LumaMeter.xcodeproj
```

1. Select the **`ColorFilm E`** scheme and your connected iPhone.
2. Under **Signing & Capabilities**, choose your own Apple ID **Team** (a free personal account works) and update the Bundle Identifier if needed.
3. Press `Cmd + R`, then trust the developer certificate on iPhone under **Settings → General → VPN & Device Management**.

To build an unsigned `arm64` Release IPA locally with SHA-256 verification:

```bash
bash ios/build-ipa.sh
```

> Note: The project folder and Swift module name remain `LumaMeter` to preserve local data compatibility. Generated `ios/*.xcodeproj`, `ios/.team_id`, `dist/`, and `*.ipa` artifacts are git-ignored so personal signing IDs and binaries are never committed.

### Browser Prototype (Zero Dependencies)

```bash
node preview/optics.test.mjs
node preview/server.mjs
```

Open `http://localhost:4173` in your browser.

---

## License & Attribution

- **Source code:** [GNU General Public License v3.0 (GPL-3.0)](LICENSE).
- **Spectral film & paper profiles (`ios/LumaMeter/Spektra/ModelData/`):** [CC BY-SA 4.0](ios/LumaMeter/Spektra/ModelData/SPEKTRAFILM_LICENSE.txt) by Andrea Volpato (`spektrafilm`).
- **Audio cues (`ios/LumaMeter/Audio/`):** Freesound recordings under CC BY 4.0 / CC0 1.0.
- **Color/RNG references:** BSD-3-Clause (`Colour 0.4.6`, `Random123`, `NumPy`).

See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for complete attributions and trademark notices. Contributions are welcome—please read [CONTRIBUTING.md](CONTRIBUTING.md).
