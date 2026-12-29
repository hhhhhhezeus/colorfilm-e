# Changelog

All notable changes to **ColorFilm E** will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2026-12-29

Initial open-source release of **ColorFilm E** for iOS 17+ alongside the browser interactive prototype (`preview/`).

### Added
- **Light Meter Workspace**: Aperture/shutter priority with knurled 1/3-stop dial, Matrix / Center-Weighted / Spot / Highlight-Weighted metering, Zone 0–X & A/B contrast analysis, equivalent exposure strip, optical depth-of-field & hyperfocal scale, reciprocity curves with OLED red-safelight bulb timer, body speed/aperture limits, filter compensation, sensor calibration, exposure logs with roll archiving and CSV / Markdown / ExifTool export, and one-tap handoff to the camera.
- **Film Camera Workspace**: 18 `81λ` spectral film stocks (C-41, ECN-2, E-6, K-14), 6 film formats (`135`, `645`, `6×6`, `6×7`, `4×5`, and authentic Hasselblad **XPan `65 × 24 mm`** with 14 KS-1870 sprocket holes, `66.5 mm` pitch, and 20 exp/roll) with automatic sensor-area-maximizing orientation, multi-lens support, draggable `-2.0` to `+2.0 EV` hardware exposure bias ruler, PRO manual controls (WB / shutter / ISO / variable aperture), direct Xenon flash optical pipeline with TTL pre-flash compatibility, 5 real recorded mechanical shutter & film-wind audio sets, GPU film edges (`KS-1870` / `BH-1866` perforations & factory edge prints), quartz LED date back, hardware volume / Camera Control shutter trigger, and non-blocking background developing queue.
- **Release Packaging**: Added `ios/build-ipa.sh` to build unsigned `arm64` Release device `.ipa` packages with SHA-256 checksums for free Apple ID sideloading (Sideloadly / AltStore / SideStore).
- **Light Table Workspace**: Anodized graphite LED box with 5-step dimming, 3 color temperatures, automatic XDR HDR highlight backlight (`SDR / Natural HDR / Vivid HDR`), negative ↔ de-masked developing transitions, high-contrast factory edge lettering, `4× / 8× / 12×` optical inspection loupe, filtering/sorting, and contact sheet export.
- **Darkroom Workspace**: Full `81λ` print/scan editing, push/pull stops, spectral filter corrections, enlarger Y/M shift & preflash, silver-halide grain (enhanced tactile 135 default), multi-octave red halation, diffusion filters, DIR couplers, PRO 48-bin RGB+luma histogram, draggable split-curtain comparison, reusable Formula Library, swipe-right journal cards, and multi-select batch operations with **Select All / Deselect All**.
- **Studio Profile Workspace**: Film activity calendar heatmap, shot/roll/meter/pick stats, top stock distribution, daily photography wisdom, 3 themes, 120Hz Bento modular tab recomposition transitions, and automatic holiday launch Easter eggs.
- **Open-Source Documentation**: Added `LICENSE` (GPL-3.0), `THIRD_PARTY_NOTICES.md`, bilingual `README.md` / `README_EN.md`, `CONTRIBUTING.md`, `CHANGELOG.md`, and GitHub issue/PR templates.
