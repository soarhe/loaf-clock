# LoafClock — Dynamic Sourdough Timeline & Starter Coach (iOS 17+)

基于「双商店零巨头扫描（Apple App Store + Google Play US）+ 真实差评拆解」选出的 100% 本地离线、零云端推理成本 iOS 独立应用。

## 核心差异化（直击竞品高频痛点）
1. **湿手动态顺延 + iPhone 灵动岛 Live Activities**：任一步骤点 `+15m Later` 或 `Done Now`，后续发酵/折叠/冷藏/预热/烘烤全链路与本地通知、灵动岛倒计时自动联动顺延。
2. **按室温倒推发酵曲线 + 双单位**：支持 `°F / °C` 室温输入、自定义含水率（60%–100%）与冷藏发酵时长（4–24h），自动换算 `grams` 与 `US cups`。
3. **内置 Gluten-Free 模式**：自动切换单次轻柔折叠与高含水率配方，不把无麸质面团按普通高筋面团折散。
4. **14 天真实养酵母向导（永久免费，零伪 AI）**：阶段喂养比 + 异常排查卡 + `PhotosPicker` 瓶身照片前后对比（`Previous vs Latest`）。
5. **透明变现与数据主权**：前 2 次完整烘烤免费体验，第 3 次触发 StoreKit 2 付费墙（\$19.99/年含 7 天试用，或 \$29.99 买断），JSON 备份永久免费导出。

## 目录结构
- `LoafClock.xcodeproj`：双 Target 完整 Xcode 工程（`LoafClock` 主 App + `LoafClockWidget` 灵动岛扩展，Scheme 已绑定 `AppHost/LoafClock.storekit`）。
- `AppHost/`：主程序入口、WidgetBundle、`Info.plist`、`Assets.xcassets`（含 1024×1024 AppIcon）、`LoafClock.storekit` 沙盒配置。
- `Sources/LoafClockCore/`：纯 Swift 发酵调度引擎、烘焙数学、14 天养酵母向导、权益策略。
- `Sources/LoafClockApp/`：SwiftUI 原生界面、`BakeStore`、StoreKit 2 管理器、`PhotoStorage` 本地压缩存储、`LoafBakeLiveActivityWidget`。
- `Tests/LoafClockCoreTests/`：核心算法与序列化单元测试（9/9 通过）。
- `docs/wiki/README.md`：项目架构与设计决策 Wiki。
- `docs/LAUNCH_KIT.md`：美区 ASO、5 张首图文案、`r/Sourdough` 招募帖与 `#sourdoughtok` 短视频脚本。

## 快速运行与验证
```bash
# 1. 运行核心单元测试（9/9）
swift test

# 2. 命令行编译 iOS 模拟器（含主 App + 灵动岛 Widget Extension）
xcodebuild -project LoafClock.xcodeproj -scheme LoafClock \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' build

# 3. 直接在 Xcode 打开并运行（已挂载 LoafClock.storekit 本地支付沙盒）
open LoafClock.xcodeproj
```
