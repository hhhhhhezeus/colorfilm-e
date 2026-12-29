# 贡献指南 / Contributing to ColorFilm E

感谢你对 **ColorFilm E** 感兴趣！欢迎提交 Bug 反馈、功能建议和 Pull Request。

---

## 开发环境要求

- **iOS 工程**：macOS、Xcode 16+（iOS 17.0+ SDK）、[XcodeGen](https://github.com/yonaskolb/XcodeGen)（可通过 `bash ios/setup-mac.sh --install` 自动安装）。
- **核心单元测试**：Swift 5.9+（macOS 或 Xcode 工具链自带 `swift test`）。
- **浏览器原型预览**：Node.js 18+（零第三方依赖）。

## 本地开发与验证流程

1. **Fork 并克隆仓库**，从 `main` 创建你的功能分支：
   ```bash
   git checkout -b feat/your-change
   ```
2. **生成 Xcode 工程**：
   ```bash
   bash ios/setup-mac.sh --install
   open ios/LumaMeter.xcodeproj
   ```
   在 Xcode 中选择 **`ColorFilm E`** Scheme，并填入你自己的 Apple ID Team 进行真机调试。
3. **运行测试（提交 PR 前必跑）**：
   ```bash
   # Swift 核心光学与模型单元测试
   cd ios && swift test

   # 浏览器预览端光学测试
   node preview/optics.test.mjs
   ```
4. **验证 Xcode 构建无警告 / 无错误**：
   ```bash
   xcodebuild -project ios/LumaMeter.xcodeproj \
     -scheme "ColorFilm E" \
     -destination 'generic/platform=iOS Simulator' \
     CODE_SIGNING_ALLOWED=NO \
     build-for-testing
   ```

## 代码与仓库规范

- **切勿提交个人签名或本地工程状态**：不要提交 `ios/.team_id`、`ios/*.xcodeproj`、`DerivedData/`、`*.xcuserstate` 或 `.relay/`。
- **Swift 并发与警告**：工程开启了 `SWIFT_VERSION = 5.9` 与 `SWIFT_APPROACHABLE_CONCURRENCY = YES`。请保持改动范围克制，避免新增编译警告。
- **向后兼容数据模型**：修改 `DarkroomRecipe`、`ExposureLogEntry` 或 `StudioProfileStore` 持久化结构时，请为新增字段提供合理的 `decodeIfPresent` 默认值，避免破坏用户已有暗房照片和测光记录。
- **变更核心公式请补单测**：光学曝光、画幅裁切、传感器利用率、倒易律或景深相关修改应在 `ios/Tests/ExposureCalculatorTests.swift` 中补充测试。

## 开源协议与素材合规

提交 PR 前请确认你的贡献符合本仓库的分层许可要求：

- **源代码**：须兼容 **GNU GPL v3.0 or later**（见 [LICENSE](LICENSE)）。
- **光谱档案与衍生 LUT**（`ios/LumaMeter/Spektra/ModelData/`）：保留 **CC BY-SA 4.0** 协议与 Andrea Volpato 署名，请勿删除或修改 `SPEKTRAFILM_LICENSE.txt`；若改动档案请同步更新 `ModelData/CHANGELOG.txt`。
- **音频、图标与其他资源**：仅接受自有创作或明确允许再分发的开放协议素材（如 CC0 / CC BY），并在 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 中补充来源与授权链接。

提交 Pull Request 时，请使用仓库内置的 [PR 模板](.github/PULL_REQUEST_TEMPLATE.md) 说明改动内容、测试结果和许可确认。
