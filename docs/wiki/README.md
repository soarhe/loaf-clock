# LoafClock 项目 Wiki

## 1. 背景与目标
- **选品依据**：2026-12 双商店（Apple App Store US + Google Play US）扫描验证，酸面包（`sourdough` / `sourdough starter`）赛道双端均**无万评巨头**（美区 iOS 头部 `Loaflo` 仅 599 评且近期 4 国差评均分跌至 2.65★，`Rise: Baking` 仅 339 评，Google Play 头部仅 67 评），且客单价已验证（\$12.99–\$39.99/年）。
- **核心目标**：用 100% 本地原生 SwiftUI + ActivityKit + StoreKit 2 架构打造高毛利、零服务器成本的极简酸面包计时器，解决「流程刚性无法顺延、伪 AI 识别乱打分、缺少克重/无麸质支持、订阅取消体验差」四大痛点。
- **非目标（Non-goals）**：不做云端账号系统、不做社区 Feed、不做烧 Token 的 AI 拍照识别打分。

## 2. 关键架构与模块边界

```mermaid
flowchart TD
    AppHost["AppHost (LoafClock.app)"] --> UI["LoafClockUI (SwiftUI + BakeStore + StoreKitManager)"]
    WidgetHost["AppHost (LoafClockWidget.appex)"] --> LiveAct["LoafBakeLiveActivityWidget (ActivityKit / Dynamic Island)"]
    UI --> Core["LoafClockCore (FermentationEngine / BakerMath / StarterGuide / EntitlementPolicy)"]
    LiveAct --> Core
    UI --> Disk["On-Device Storage (loafclock_state.json + Documents/LoafClockPhotos)"]
    UI --> SK2["StoreKit 2 (AppHost/LoafClock.storekit)"]
```

- **`LoafClockCore`**：零 UI 依赖的纯 Swift 模块，负责温度-发酵曲线倒推、`+15m / Done Now` 级联顺延算法、克重/美制杯勺换算、14 天养酵母阶段与排查规则、权益判定。
- **`LoafClockUI`**：原生 Apple HIG 界面（无渐变堆砌），内含：
  - `BakeStore`：统一状态源 + JSON 持久化 + `UNUserNotificationCenter` 调度 + `ActivityKit` 灵动岛状态同步。
  - `StoreKitManager`：完整 StoreKit 2 流程（商品拉取、`isEligibleForIntroOffer` 资格检测、验签、`Transaction.updates` 监听、`AppStore.sync()` 恢复购买）。
  - `PhotoStorage`：本地 JPEG 压缩存储（`Documents/LoafClockPhotos`），零云端流量。
- **`LoafClock.xcodeproj`**：双 Target 工程（由 `scripts/generate_xcode_project.py` 可复现生成），自动将 `LoafClockWidget.appex` 嵌入 `LoafClock.app/PlugIns/`，并在 Run Scheme 挂载 `AppHost/LoafClock.storekit`。

## 3. 核心设计取舍（Trade-offs）
1. **为什么拒绝 AI 拍照测酵母**：竞品 `Loaflo` 差评重灾区正是拍照扫描卡死与重复伪造评分；改用「人工滑块记录倍率 + `PhotosPicker` 前后照片并排对比 + 结构化 14 天排查卡」，既真实可靠，又把后端推理成本压到 \$0。
2. **为什么同时提供 \$19.99/年 与 \$29.99 买断**：酸面包用户极度反感「简单计时器硬收 \$39.99/年订阅」（`Loaflo` 与 `Rise` 均有相关吐槽）；年付主推（含 7 天试用时间轴明示）+ 买断兜底，兼顾 LTV 与口碑转化。
3. **为什么采用本地 Swift Package + 轻量 AppHost 双 Target 工程**：核心逻辑可在 macOS 用 `swift test` 毫秒级回归测试（无需启动模拟器），同时 `LoafClock.xcodeproj` 完整支持 iOS 26 真机/模拟器运行、灵动岛 Widget Extension 嵌入与 StoreKit 沙盒调试。

## 4. 踩坑与已验证记录
- **Swift 6 `@MainActor` + `deinit` 并发告警**：`StoreKitManager` 中 `updatesTask` 标注 `@ObservationIgnored private nonisolated(unsafe)` 后实现 0 警告编译。
- **iOS 26 模拟器视觉复验发现并修复的 3 个真实问题**：
  1. `StarterView` 中 `Previous vs Latest` 对比卡片原直接按数组下标 `[1]`/`[0]` 取值导致顺序反转，已改为按 `date` 降序显式排序。
  2. iOS 26 Modal Sheet 不继承 `TabView` 的 `.tint(.orange)`，导致付费墙按钮回退系统蓝，已为 `PaywallView` 和 `SettingsView` 显式补齐 `.tint(.orange)`。
  3. `PlannerView` 滑块标签与 `Slider` 拆成两行导致首屏密度偏低，已合并为紧凑单行 `VStack`。
- **最新验证结果（2026-12-20，双引擎红队 R1 复修后）**：
  - 双路红队评审落盘：[`docs/reviews/codex_review_r1.md`](../reviews/codex_review_r1.md)（Codex `cubapi-gpt-6.3-astra` / high，初审 `No-Go`）与 [`docs/reviews/deepseek_review_r1.md`](../reviews/deepseek_review_r1.md)（DeepSeek `cubapi-deepseek-v4.1-flash` / max，初审 `No-Go`）。
  - 已全部修复 5 项 P0 与核心 P1：Guideline 3.1.2/5.1.1 付费墙合规（EULA + Privacy Policy + 自动续订说明 + 禁硬编码兜底价 + 去除调试文案）、StoreKit 2 离线冷启权益解耦与单飞去重、`earliestReadyTime` 倒推防过去与最终出炉通知、高温一发时长单源对齐、进行中/超时 `+15m` 语义与 `Done Now` 幂等、损坏 JSON 隔离备份防静默覆盖、ImageIO 后台降采样防 48MP 内存峰值、前台通知 Delegate、`Activity.update` 串行更新、`LoafClockLiveActivity` 扩展模块隔离（`APPLICATION_EXTENSION_API_ONLY = YES`）。
  - `swift test`：**12/12 通过**（9 项 Core 回归 + 3 项 BakeStore 持久化/免费额度测试，0 警告）。
  - `xcodebuild`（iPhone 17 Pro iOS 26.5 Simulator）：`LoafClock.app` + 独立隔离的 `LoafClockWidget.appex` 验证通过（`** BUILD SUCCEEDED **`）。

## 5. 待决事项（Open Questions & 上架前硬门槛）
- **外部配置门槛（代码外必须由开发者完成）**：
  1. 已部署公开 Privacy Policy 页面 `https://soarhe.github.io/loaf-clock/privacy.html`（上线前将页面底部联系邮箱替换为你的常用邮箱并同步填入 ASC）。
  2. 为 `LoafClock` 与 `LoafClockWidget` 配置 Apple Developer Team ID 与专属 Bundle ID，在 ASC 建好 `com.loafclock.pro.annual`（含 7-day Free Trial Intro Offer）与 `com.loafclock.pro.lifetime`。
  3. 使用真机完成 Release Archive、ASC Sandbox 真实交易（年订/试用/买断/断网冷启/恢复）以及超过 8 小时冷藏后的本地通知与出炉提醒实测。
- 通过 `r/Sourdough` 首批 20 名 TestFlight 烘焙者实测，校准 18°C 以下冬季低温与 27°C 以上夏季高温的一发曲线系数。
