# LumaMeter（光尺）

一款为 **iPhone** 打造的精密测光表应用，采用 **原生 SwiftUI + AVFoundation** 架构，并附带一套零依赖、高保真、可在 Windows/Mac 浏览器直接实时把玩的 **iPhone 16 Pro 交互原型**。

---

## 核心功能

- **四档曝光模式 (`P` / `A` / `S` / `M`)**
  - **P / P\***：真实程序曝光线，转动滚花拨盘可进行 **程序偏移（Program Shift）**，在保持总曝光量 EV 不变的前提下快速切换景深与快门组合。
  - **A（光圈优先）**：锁定光圈，自动解算 1/3 档标准快门，超范围自动提示过曝/欠曝档数。
  - **S（快门优先）**：锁定快门，自动解算 1/3 档标准光圈。
  - **M（手动）**：光圈、快门完全独立调节，底部标尺实时显示偏移 EV（负暗 / 正亮），并提供 **一键「归零」** 自动匹配快门。
- **四种相机级测光模式**
  - **评价测光（Matrix）**：5×5 网格对数加权平均，中央微加权并抑制顶部天空高光干扰。
  - **中央重点（Center-Weighted）**：中央圆区 60% / 周边 40% 经典加权。
  - **点测光（Spot）**：支持在取景画面任意位置拖动 3% 十字准星，实时显示该点 EV 与 Zone 区域。
  - **高光重点（Highlight-Weighted）**：按 97 分位高光锚定于中灰 `+2.3 EV` 以上，防止霓虹与逆光高光死白。
- **进阶摄影“小巧思”**
  - **安塞尔·亚当斯区域曝光法（Zone 0–X）**：11 阶灰度标尺 + 实时指针 + **A/B 双点差值测光**（自动判断反转片 / 彩色负片 / 数码 RAW 宽容度）。
  - **经典旁轴焦段框线**：`24 / 28 / 35 / 50 / 85mm` 光学暗角框线切换。
  - **AEL 测光锁定**：锁定硬件测光与当前 EV100，重新构图无偏移。
  - **实时辅助视觉**：环境色温（Kelvin + G/M 偏色）、64-bin 亮度直方图、动态 **过曝斑马纹** 与电影级 **伪色曝光热力图（False Color IRE）**。
  - **胶片曝光笔记**：一键保存当前缩略图、张号、光圈快门、ISO、测光模式、色温、框线与 A/B 反差，支持可编辑胶卷名称与备注，以及导出 **CSV / Markdown**（iOS 原生支持地点坐标记录）。
- **三套可一键切换的界面美学**
  1. **精密相机仪表风**：哑光深灰金属 · 朱红指针 · 莱卡 / 世光质感
  2. **现代专业取景器 HUD**：纯黑 OLED · 极细网格 · 青柠示波器配色
  3. **复古银灰机械风**：拉丝钛银 · 暖白表盘 · 珐琅橙红刻度

### 竞品痛点调研与针对性改进

综合调研了 **Lightme**、**myLightMeter Pro**、**LightMate**、**Pocket Light Meter** 与胶片社区（r/AnalogCommunity）的真实反馈后，已将下列针对性优化整合进 **预览原型与原生 iOS 工程**：

| 常见手机测光表痛点 | LumaMeter 改进方案 |
| --- | --- |
| 单个组合来回拨盘太慢 | **同屏 5 组等效曝光条**（借鉴 Lightme）：一键秒切相邻整档光圈/快门组合 |
| 暗光室内/夜景测光普遍欠曝 | **传感器校准（±2EV + 参考表一键对齐）** + **暗光 `< EV5` 自动提示 +0.7EV 防欠曝** |
| 长曝倒易律失效需要另开查表App | 内置 **7 种经典胶卷倒易律曲线** + **B门倒计时器**（含完成提示音） |
| 滤镜/ND 减光系数易忘或算错方向 | 内置 `Y2 / O2 / R25 / ND8 / ND64 / ND1000` 滤镜补偿，激活时取景框高亮提醒 |
| 老相机快门/光圈档位超限无法设定 | 内置 **机身档位限位**（Leica M / Nikon FM2 / 哈苏 500C/M / 全范围） |
| 功能太多界面拥挤 vs 太简陋不够用 | **极简街拍 / 专业测光双模式一键切换** + **黑白影调预览** + **1x/2x/3x 光学长焦测光** |
| 单手握持举手机戳屏幕不稳 | 映射 **物理音量键 / 操作键**（iOS 17.2+ `AVCaptureEventInteraction`；网页端侧键可点击 + `Space`/`Enter`/`Z`） |

---

## 目录结构

```text
luma-meter/
├── preview/                  # Windows/Mac 浏览器直接运行的交互预览（零依赖）
│   ├── server.mjs            # Node 静态服务器 (http://localhost:4173)
│   ├── optics.js             # ISO 2720 / APEX 光学与像素级测光引擎
│   ├── optics.test.mjs       # 8 组光学物理单元测试
│   ├── scenes.js             # 4 个内置高动态范围测试场景 + 摄像头接入
│   ├── haptics-audio.js      # Web Audio 机械拨盘/快门音效
│   ├── tokens.css            # 3 套主题设计令牌
│   ├── styles.css            # iPhone 16 Pro 机身与仪表界面样式
│   ├── index.html
│   └── app.js
└── ios/                      # 原生 iOS SwiftUI + AVFoundation 工程
    ├── project.yml           # XcodeGen 工程描述（iOS 17+）
    ├── Package.swift         # SwiftPM 核心计算包（可独立运行 swift test）
    ├── LumaMeter/
    │   ├── Info.plist
    │   ├── Models/           # ExposureModels / ThemeModels
    │   ├── Engine/           # ExposureCalculator / CameraMeteringEngine / HapticsEngine / ExposureLogStore
    │   └── Views/            # MainMeterView / ViewfinderView / ZoneSystemBar / ExposureNeedleView / KnurledDialView / ModeSelectorBar / ExposureLogSheet
    └── Tests/
        └── ExposureCalculatorTests.swift
```

---

## 快速体验

### 1. 在 Windows / 浏览器实时预览（推荐先看效果）

```powershell
# 运行光学与测光引擎单元测试
node preview/optics.test.mjs

# 启动交互预览服务器
node preview/server.mjs
```

打开浏览器访问 `http://localhost:4173` 即可切换三套风格、体验 P/P\*/A/S/M、点测光拖拽、Zone A/B 双点测反差、斑马纹/伪色、曝光笔记，也可以点击右侧 **「启用电脑摄像头实时测光」** 接入真实画面。

### 2. 在 Mac / Xcode 构建并安装到 iPhone

```bash
cd ios

# 可选：单独运行核心算法 Swift 单元测试
swift test

# 使用 XcodeGen 生成 .xcodeproj（需 brew install xcodegen）
xcodegen generate
open LumaMeter.xcodeproj
```

在 Xcode 中选择你的 Apple Developer 签名团队与目标 iPhone 真机，点击 Run 即可使用真实相机传感器硬件测光、色温读取与 CoreHaptics 机械拨盘震动。

---

## 光学公式约定

- **标准 EV 换算**：`sceneEVAtISO = EV100 + log2(ISO / 100)`
- **曝光补偿符号**：`targetEV = sceneEVAtISO - evComp`（正补偿 = 画面更亮 = 进光更多 = 更低 `targetEV`）
- **手动档偏移**：`deltaEV = sceneEVAtISO - setEV`（负值 = 欠曝/偏暗，正值 = 过曝/偏亮）
- **区域曝光映射**：`Zone = clamp(5 + (spotEV100 - exposureEV100), 0, 10)`（`Zone V` 严格锚定 18% 中灰）
