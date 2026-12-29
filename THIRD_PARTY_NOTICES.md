# Third-Party Notices & Attribution / 第三方声明与致谢

**ColorFilm E** is an independent open-source iOS application and browser preview. It is **not affiliated with or endorsed by** the upstream open-source projects or any camera/film manufacturer listed below.

This file summarizes the licenses and provenance of third-party code, spectral film profiles, color-science references, and recorded mechanical audio included in or adapted by this repository. Full upstream license texts remain preserved in their original directories.

---

## 1. Spectral Film Emulation Engine & Measured Profiles

### spektrafilm (Code: GPL-3.0 · Profiles: CC BY-SA 4.0)
- **Author:** Andrea Volpato
- **Source:** https://github.com/andreavolpato/spektrafilm
- **Upstream Revision:** `3bb2c2d2801ff68b92019cf1dbcbb133d60832bc`
- **Role in ColorFilm E:**
  - The native Swift & Metal 81-wavelength (`81λ`) film/print/scan rendering pipeline (`ios/LumaMeter/Spektra/Core/`, `ios/LumaMeter/Spektra/Metal/`, and `*.metalSource` shaders) is licensed under **GNU GPL v3.0 or later** ([LICENSE](LICENSE), [Spektra/ModelData/LICENSE.txt](ios/LumaMeter/Spektra/ModelData/LICENSE.txt)).
  - The measured film/paper spectral profiles and derived numerical tables under `ios/LumaMeter/Spektra/ModelData/` (`StockProfiles.json`, `GamutBoundary.f64`, `HanatosTables.f64`, `InputCompressionMaps.f64`, etc.) remain licensed under **Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)** ([SPEKTRAFILM_LICENSE.txt](ios/LumaMeter/Spektra/ModelData/SPEKTRAFILM_LICENSE.txt)).
  - Modifications made to the serialized profile tables are documented in [ios/LumaMeter/Spektra/ModelData/CHANGELOG.txt](ios/LumaMeter/Spektra/ModelData/CHANGELOG.txt).
- **Hanatos Irradiance Spectra:** Shared irradiance spectra (`HanatosSpectra.f16`) were provided upstream by **hanatos / Johannes Hanika** and retain their exact Float16 values.

> Suggested upstream attribution:
> Derived from `spektrafilm` by Andrea Volpato (https://github.com/andreavolpato/spektrafilm), licensed CC BY-SA 4.0 (profiles) and GPL-3.0 (code).

### SpektraLab & Film-Simulation Light Table Adaptations (GPL-3.0)
- **SpektraLab Authors:** Hanze Qiu (`JamesQiu2005`) and SpektraLab contributors
- **Source:** https://github.com/JamesQiu2005/SpektraLab
- **Film-Simulation Contributors:** `trouble123456` and Film-Simulation contributors (https://github.com/trouble123456/Film-Simulation)
- **License:** GNU GPL v3.0 or later
- **Role in ColorFilm E:**
  - The iOS light table and authentic film-strip geometry/imprint port (`ios/LumaMeter/Views/LightTableComponents.swift`, `ios/LumaMeter/Spektra/Support/FilmEdgeLayout.swift`, `ios/LumaMeter/Spektra/ModelData/edgeTapes.bin`) adapts film-stock edge data, transmission curves, strip geometry, and light box controls from SpektraLab / COLORFILM E desktop light table sources.
  - Original notices are preserved unchanged in [`ios/LumaMeter/Spektra/ModelData/LightTableNotices/`](ios/LumaMeter/Spektra/ModelData/LightTableNotices/):
    - [`SOURCE.txt`](ios/LumaMeter/Spektra/ModelData/LightTableNotices/SOURCE.txt)
    - [`COLORFILM-NOTICES.txt`](ios/LumaMeter/Spektra/ModelData/LightTableNotices/COLORFILM-NOTICES.txt)
    - [`ProofRoom-NOTICES.txt`](ios/LumaMeter/Spektra/ModelData/LightTableNotices/ProofRoom-NOTICES.txt)
    - [`CC-BY-SA-4.0-profiles.txt`](ios/LumaMeter/Spektra/ModelData/LightTableNotices/CC-BY-SA-4.0-profiles.txt)
    - [`LICENSE`](ios/LumaMeter/Spektra/ModelData/LightTableNotices/LICENSE)

---

## 2. Color Science & Random Sampling References (BSD-3-Clause)

The native Metal/Swift engine references algorithms from the following BSD-3-Clause projects. Full copyright notices and disclaimers are preserved in [`ios/LumaMeter/Spektra/ModelData/ThirdPartyNotices.txt`](ios/LumaMeter/Spektra/ModelData/ThirdPartyNotices.txt):

- **Colour 0.4.6** — CAM16/UCS algorithm reference  
  Copyright 2013 Colour Developers · https://github.com/colour-science/colour/tree/v0.4.6
- **Random123** — native random sampling implementation reference  
  Copyright 2010–2012, D. E. Shaw Research · https://github.com/DEShawResearch/random123
- **NumPy random distributions** — native random sampling implementation reference  
  Copyright (c) 2005–2017, NumPy Developers · https://github.com/numpy/numpy

---

## 3. Mechanical Shutter & Film-Wind Audio (`ios/LumaMeter/Audio/`)

All recorded sound cues are sourced from Freesound and edited (sliced, filtered, peak-normalized, faded, and encoded to mono AAC `.m4a`). Full source notes are kept in [`ios/LumaMeter/Audio/AUDIO_CREDITS.txt`](ios/LumaMeter/Audio/AUDIO_CREDITS.txt).

| Files | Original Recording & Author | Source | License |
| --- | --- | --- | --- |
| `hasselblad_shutter.m4a`, `hasselblad_wind.m4a` | *"hasselblad 500cm shutter.wav"* by `tim.kahn` (with Blue Moon Camera and Machine) | https://freesound.org/people/tim.kahn/sounds/155758/ | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `leica_m3_shutter.m4a`, `leica_m3_wind.m4a` | *"Leica M3 Shutter sound"* by `petrich0r` | https://freesound.org/people/petrich0r/sounds/683763/ | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `nikon_fm2_shutter.m4a`, `nikon_fm2_wind.m4a` | *"Nikon FM2 a.wav"* by `hmilleo` | https://freesound.org/people/hmilleo/sounds/412542/ | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `rollei_shutter.m4a` | *"Rolleiflex 02a.wav"* by `hmilleo` | https://freesound.org/people/hmilleo/sounds/404845/ | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `rollei_wind.m4a` | *"shutter, camera_shutter, photo, rolleiflex"* by `treesound1951` | https://freesound.org/people/treesound1951/sounds/784844/ | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `contax_shutter.m4a` | *"analog camera wind and shutter click #2"* by `jgrzinich` | https://freesound.org/people/jgrzinich/sounds/170139/ | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `contax_wind.m4a` | *"35mm SLR camera shutter and wind.wav"* by `Pantax` | https://freesound.org/people/Pantax/sounds/702415/ | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |

---

## 4. Trademarks

All film stock names, camera model names, paper names, and brand marks referenced for factual simulation or compatibility (including **Kodak**, **Portra**, **Gold**, **Ultramax**, **Ektar**, **Vision3**, **Ektachrome**, **Kodachrome**, **Fujifilm**, **Provia**, **Velvia**, **Pro 400H**, **Superia**, **Hasselblad**, **XPan**, **Leica**, **Nikon**, **Rolleiflex**, and **Contax**) are the property of their respective trademark owners. ColorFilm E is an independent community project and has no affiliation with any of these companies.

If you believe an attribution or license notice is missing or inaccurate, please open an issue on this repository.
