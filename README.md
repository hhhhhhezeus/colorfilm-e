# ColorFilm E

[English](README_EN.md) · **简体中文**

![iOS 17+](https://img.shields.io/badge/iOS-17.0%2B-1C1C1E?logo=apple)
![Swift 5.9+](https://img.shields.io/badge/Swift-5.9%2B-F05138?logo=swift&logoColor=white)
![Metal 81λ](https://img.shields.io/badge/Engine-Metal%2081%CE%BB%20Spectral-E9B143)
![License GPL-3.0](https://img.shields.io/badge/Code-GPL--3.0-blue)
![Profiles CC BY-SA 4.0](https://img.shields.io/badge/Profiles-CC%20BY--SA%204.0-4F9970)

一款为 **iPhone** 打造的原生胶片摄影工作台，集 **硬件级测光表、81λ 光谱胶片相机、XDR HDR 观片台、全功能物理暗房与摄影手记** 于一体。采用 **SwiftUI + AVFoundation + Metal / CoreImage** 原生架构，并附带一套零依赖、可在浏览器直接实时体验的测光表交互原型（`preview/`）。

## 真机界面

<p align="center">
  <img width="23%" src="docs/screenshots/light-meter.png" alt="测光表" />
  <img width="23%" src="docs/screenshots/light-table.png" alt="观片台" />
  <img width="23%" src="docs/screenshots/darkroom.png" alt="物理暗房" />
  <img width="23%" src="docs/screenshots/film-journal.png" alt="摄影手记" />
</p>
<p align="center"><sub>测光表 · 观片台 · 暗房 · 摄影手记</sub></p>

<p align="center">
  <img width="90%" src="docs/screenshots/landscape-camera.png" alt="横屏胶片相机" />
</p>
<p align="center"><sub>横屏胶片相机</sub></p>

**[下载最新 IPA，查看安装指南](https://github.com/hhhhhhezeus/colorfilm-e/releases/latest)**

---

## 81λ 物理光谱胶片管线与上游说明

**ColorFilm E** 不是套用静态 3D LUT 的普通滤镜应用，而是基于开源物理胶片模型在 **Metal GPU** 上逐像素运行 **81 波段连续光谱模拟（`380 nm – 780 nm`，步进 `5 nm`）**：

- **核心胶片渲染管线与实测档案**：移植并衍生自 **Andrea Volpato** 的开源项目 [**`spektrafilm`**](https://github.com/andreavolpato/spektrafilm)（渲染管线代码遵循 **GPL-3.0**，18 款胶卷与相纸实测光谱档案遵循 **CC BY-SA 4.0**）。
- **观片台连片几何与物理边字适配**：适配自 **Hanze Qiu（`JamesQiu2005`）** 的开源项目 [**`SpektraLab`**](https://github.com/JamesQiu2005/SpektraLab)（**GPL-3.0**）。
- **独立声明**：ColorFilm E 为独立开源项目，与 `spektrafilm`、`SpektraLab` 及任何胶片/相机品牌官方无隶属或背书关系。

```text
Linear RGB
  → Hanatos 81λ 光谱上采样（含 UV / IR 滤镜窗口）
  → 胶卷三层感色灵敏度积分
  → 光学柔光 / 多倍频程光晕散射（Halation & Scatter）
  → H&D 特性密度曲线 & DIR 显影抑制剂耦合
  → 物理银盐颗粒与染料云（按画幅物理尺寸 36–120mm 缩放）
  → 81λ 放大机相纸光学印相（底片直扫与反转片可跳过）
  → 81λ 观察光源 & CIE XYZ 积分 → CAM16-UCS 色域压缩
  → sRGB / XDR HDR 输出
```

完整署名、修改记录与第三方协议见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。

---

## 五大核心工作区

### 1. 测光表（Light Meter）
- **双优先拨轮模式**：光圈优先（A）/ 快门优先（S），支持滚花拨盘 1/3 档调节与感光度解锁。
- **四种相机级测光方式**：评价测光（5×5 网格对数加权）、中央重点（60/40 加权）、点测光（可拖拽 3% 十字准星）、高光重点（97 分位防过曝）。
- **区域曝光法与分析面板**：Zone 0–X 标尺与 **A/B 双点反差测量**、同屏 **等效曝光条**、基于画幅弥散圆计算的 **光学景深与超焦距标尺**。
- **胶片工具箱**：经典胶卷 **倒易律失效曲线**、OLED 红光暗房模式 **B 门倒计时器**、老机身快门/光圈档位限位（Leica M / Nikon FM2 / 哈苏 500C/M 等）、黄橙红与 ND 滤镜补偿、传感器校准（±2 EV）。
- **辅助视觉与笔记**：环境色温（Kelvin + G/M 偏色）、64-bin 亮度直方图、黑白预览、斑马纹、伪色（False Color IRE）、`24–85mm` 旁轴框线；曝光笔记支持 **自动胶卷归档**、地点坐标及 **CSV / Markdown / ExifTool 脚本** 导出；支持 **一键带入胶片机拍摄**。

### 2. 胶片相机（Film Camera）
- **18 款 81λ 物理光谱胶卷**：覆盖 **C-41 彩负**（Portra 160/400/800/800+1、Gold 200、Ultramax 400、Ektar 100、Pro 400H、C200、X-TRA 400）、**ECN-2 电影卷**（Vision3 50D/250D/200T/500T，支持标志性红光晕）以及 **E-6 / K-14 正片**（Provia 100F、Velvia 100、Ektachrome E100、Kodachrome 64）。
- **6 种经典画幅 & 传感器面积最大化**：`135` / `645` / `6×6` / `6×7` / `4×5` / `XPan`，横竖握持及切换画幅时自动匹配 **更大传感器利用面积** 的构图方向，并支持手动翻转与物理画幅颗粒比例联动（`36 / 56 / 70 / 120 / 65mm`）。
- **专业拍摄控制**：可拖拽 `-2.0 ~ +2.0 EV`（1/3 EV 步进）实时硬件曝光补偿标尺；PRO 模式解锁 **手动白平衡 / 快门 / ISO / 可变光圈**（视设备支持）与长按 AF/AE 分离测光；多焦段镜头切换。
- **胶片直闪与真实机械音效**：针对 35mm 机顶氙灯优化的直闪光学管线（预闪 TTL 自动兼容、感知 sRGB 曲线保护暗部细节）；内置 **5 套 Freesound 真实录音** 机械快门与过片音效（哈苏 500C/M、莱卡 M3、尼康 FM2、禄来双反、Contax/35mm SLR）。
- **物理片边、日期背与后台显影**：基于 Metal 的真实片基与齿孔（KS-1870 / BH-1866）、原厂边字、石英 LED 日期背；支持 **音量键与相机控制肩键** 触发快门；后台串行显影队列不阻塞连拍。

### 3. 观片台（Light Table）
- **石墨铝灯箱与自动 XDR HDR**：5 档调光、3 种色温（3200K / 5000K / 6500K），支持 **标准 SDR / 自然 HDR / 明亮 HDR** 高光透射显示。
- **底片 ↔ 去色罩沉浸切换**：带暗房显影盘状态过渡动画与透明白边齿孔、高对比原厂边字。
- **拟真光学放大镜**：支持 `4× / 8× / 12×` 倍率切换与滚花金属镜筒视差高光，可在整板拼片和单张详情上直接使用。
- **胶片整理与印相接触页**：按胶卷、印记、有备注筛选排序，支持生成 **Contact Sheet（印相接触页）** 并含红蜡笔精选标记。

### 4. 暗房（Darkroom）
- **81λ 物理冲印精修**：相纸放大 / 底片直扫 / 黑白银盐切换、迫冲（-1 ~ +2 档）、光谱校色滤镜、放大机黄/品校色与预闪、银盐颗粒（`particle_area_um2` 与柔化可调，默认 135 颗粒质感增强）、多倍频程红光晕、柔光镜、DIR 耦合剂。
- **专业检视工具**：PRO 48-bin RGB + 亮度直方图、可拖拽分屏拉帘对比、配方库（Formula Library）与一键复位。
- **手记与批量操作**：卡片右滑呼出胶片手记（文字 / 心情 / 天气 / 地点 / 印记 / Emoji）；多选模式支持 **顶部与底部一键全选 / 取消全选**，批量导出、生成印相页、套用配方或删除。

### 5. 我的（Studio Profile）
- 胶片月历热力图、总快门数 / 折合卷数 / 测光次数 / 精选统计、Top 常用胶卷分布、每日摄影箴言、三套主题外观（深色仪表 / 日光纸感 / 极简暗房），以及内置 **Bento 模块重组 Tab 切换动效** 与隐藏节日开屏彩蛋。

---

## 目录结构

```text
colorfilm-e/
├── LICENSE                         # GNU GPL v3.0 协议全文
├── THIRD_PARTY_NOTICES.md          # 上游引擎、光谱数据、算法与音频版权声明
├── CONTRIBUTING.md                 # 贡献指南
├── CHANGELOG.md                    # 更新日志
├── README.md / README_EN.md        # 中 / 英文说明
├── .github/                        # Issue 与 PR 模板
├── preview/                        # 零依赖浏览器交互原型（Windows/Mac 通用）
│   ├── server.mjs                  # Node 静态服务器 (http://localhost:4173)
│   ├── optics.js                   # ISO 2720 / APEX 光学与像素级测光引擎
│   ├── optics.test.mjs             # 光学物理单元测试
│   └── ...
└── ios/                            # 原生 iOS SwiftUI + AVFoundation + Metal 工程
    ├── project.yml                 # XcodeGen 工程描述（iOS 17+，Scheme: ColorFilm E）
    ├── Package.swift               # SwiftPM 核心计算包（可独立运行 swift test）
    ├── setup-mac.sh                # 一键运行单测并生成 LumaMeter.xcodeproj
    ├── build-ipa.sh                # 一键编译未签名真机 Release arm64 IPA 并生成 SHA-256
    ├── LumaMeter/
    │   ├── Assets.xcassets/        # 应用图标与资源
    │   ├── Audio/                  # 5 套真实机械快门与过片音效 (.m4a) + AUDIO_CREDITS.txt
    │   ├── Models/                 # ExposureModels / DarkroomModels / ThemeModels
    │   ├── Engine/                 # CameraMeteringEngine / SpektraFilmEngine / ExposureCalculator / ...
    │   ├── Spektra/                # Metal 81λ 光谱引擎、着色器源码与 ModelData 光谱档案
    │   └── Views/                  # RootTabView / MainMeterView / FilmCameraView / DarkroomLabView / ...
    └── Tests/
        └── ExposureCalculatorTests.swift
```

---

## 快速开始

### 1. 直接下载 IPA 安装到 iPhone（无需 Mac · 普通免费 Apple ID）

前往 [**GitHub Releases（最新版）**](https://github.com/hhhhhhezeus/colorfilm-e/releases/latest) 下载 `ColorFilm-E-v1.0.0.ipa` 与对应的 `.sha256` 校验文件（适用 **iOS 17.0+**、`arm64` 真机未签名版，**非模拟器版**）：

1. **安装签名工具**：下载并安装 [**Sideloadly**](https://sideloadly.io)（支持 Windows / macOS；Windows 用户请安装苹果官网版 **iTunes** 与 **iCloud**，勿用 Microsoft Store 版）。
2. **连接并自签安装**：USB 连接 iPhone，将 `ColorFilm-E-v*.ipa` 拖入 Sideloadly，填入自己的普通免费 Apple ID，点击 **Start** 等待签名并安装（首次约 5–15 分钟）。
3. **开启开发者模式并信任证书**：
   - **设置 → 隐私与安全性 → 开发者模式** → 开启并按提示重启手机；
   - **设置 → 通用 → VPN 与设备管理** → 信任你的 Apple ID 开发者证书；
   - 打开 **ColorFilm E**，按提示授权相机与相册权限即可使用。
4. **7 天自动续签**：免费 Apple ID 签名有效期为 7 天（同一账号同时最多保留 3 个自签 App），Sideloadly 支持电脑开机时通过 Wi-Fi 后台自动续签；也兼容 **AltStore / SideStore**。

可选：核验下载包完整性（SHA-256）：

```bash
# macOS / Linux
shasum -a 256 -c ColorFilm-E-v1.0.0.ipa.sha256
```

```powershell
# Windows PowerShell
Get-FileHash .\ColorFilm-E-v1.0.0.ipa -Algorithm SHA256
```

### 2. 运行核心算法单元测试（SwiftPM）

```bash
cd ios
swift test
```

> 包含测光算法、Zone 系统、倒易律曲线、光学景深、画幅传感器覆盖率、片匣计数与节日日期判定等 **42 项单元测试**。

### 3. 在 Mac 上构建并安装到 iPhone（Xcode）

环境要求：macOS、Xcode 16+（iOS 17+ SDK）、[XcodeGen](https://github.com/yonaskolb/XcodeGen)（脚本可自动安装）。

```bash
# 运行单测并自动生成 ios/LumaMeter.xcodeproj
bash ios/setup-mac.sh --install

# 打开 Xcode 工程
open ios/LumaMeter.xcodeproj
```

在 Xcode 中：
1. 选择 **`ColorFilm E`** Scheme 和你的 iPhone 真机目标。
2. 在 Target 的 **Signing & Capabilities** 中，将 **Team** 切换为你自己的 Apple ID（免费个人账号即可真机调试），如有 Bundle ID 冲突可改为你自己的唯一标识（如 `com.yourname.colorfilme`）。
3. 按 `Cmd + R` 运行；首次在 iPhone 上安装需前往 **设置 → 通用 → VPN 与设备管理** 信任开发者证书。

如需自行打包未签名的真机 Release `arm64` IPA 及 SHA-256 校验文件，可直接运行：

```bash
bash ios/build-ipa.sh
```

> 提示：工程目录和模块名沿用 `LumaMeter` 以兼容旧版数据迁移；本仓库已通过 `.gitignore` 排除 `ios/*.xcodeproj`、`ios/.team_id`、`dist/`、`*.ipa` 等本地签名与构建产物，请勿将个人签名信息提交到公开分支。

### 4. 浏览器交互预览（零依赖，无需 Xcode）

```bash
# 运行预览端光学测试
node preview/optics.test.mjs

# 启动交互预览服务器
node preview/server.mjs
```

打开浏览器访问 `http://localhost:4173` 即可实时体验测光表原型。

---

## 光学公式约定

- **标准 EV 换算**：`sceneEVAtISO = EV100 + log2(ISO / 100)`
- **曝光补偿符号**：`targetEV = sceneEVAtISO - evComp`（正补偿 = 画面更亮 = 进光更多 = 更低 `targetEV`）
- **手动档偏移**：`deltaEV = sceneEVAtISO - setEV`（负值 = 欠曝/偏暗，正值 = 过曝/偏亮）
- **区域曝光映射**：`Zone = clamp(5 + (spotEV100 - exposureEV100), 0, 10)`（`Zone V` 严格锚定 18% 中灰）

---

## 开源协议与致谢

- **应用与渲染引擎源码**：遵循 [**GNU General Public License v3.0 (GPL-3.0)**](LICENSE) 开源（由于集成了基于 GPLv3 的 `spektrafilm` 与 `SpektraLab` 衍生渲染代码）。
- **胶片与相纸实测光谱档案**（`ios/LumaMeter/Spektra/ModelData/`）：保留原作者 Andrea Volpato 的 [**CC BY-SA 4.0**](ios/LumaMeter/Spektra/ModelData/SPEKTRAFILM_LICENSE.txt) 协议。
- **快门与过片音效**（`ios/LumaMeter/Audio/`）：来自 Freesound 创作者，遵循 **CC BY 4.0 / CC0 1.0**。
- **算法参考**：`Colour 0.4.6`、`Random123`、`NumPy` 遵循 BSD-3-Clause。

完整上游署名、来源链接与商标声明请查阅 [**THIRD_PARTY_NOTICES.md**](THIRD_PARTY_NOTICES.md)。

欢迎通过 Issue 或 Pull Request 参与改进，提交前请阅读 [CONTRIBUTING.md](CONTRIBUTING.md)。更新记录见 [CHANGELOG.md](CHANGELOG.md)。
