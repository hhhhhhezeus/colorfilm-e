## 改动说明 / Summary
- 解决了什么问题或新增了什么功能？
- 涉及的工作区与主要文件：

## 测试与验证 / Testing
请在本地运行并勾选已通过的检查项：

- [ ] `cd ios && swift test` 全部通过
- [ ] `node preview/optics.test.mjs` 通过（如修改 `preview/`）
- [ ] Xcode `ColorFilm E` 构建成功且无新增 Swift 警告
- [ ] 已在真机或模拟器手动验证关键交互（如适用）

## 开源合规检查 / Hygiene & Licensing
- [ ] 未提交 `ios/.team_id`、`ios/*.xcodeproj`、`DerivedData/` 或其他个人签名信息
- [ ] 新增代码兼容 GPL-3.0；新增第三方资源/音频已在 `THIRD_PARTY_NOTICES.md` 标注来源与授权
- [ ] 持久化数据模型改动保持对旧数据的向后兼容（`decodeIfPresent` 默认值）
