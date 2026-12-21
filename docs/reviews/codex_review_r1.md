# LoafClock iOS 独立红队审查报告

**审查日期：2026-12-20｜审核目标：App Store 美国区正式发布**

| 风险等级 | 数量 | 判定标准 |
|---|---:|---|
| **[P0 阻断]** | **5** | 核心功能失效、付费权益错误、重大数据丢失或明确审核合规缺口 |
| **[P1 高危]** | **16** | 正常用户路径可触发的严重体验、可靠性、变现或审核风险 |
| **[P2 建议]** | **9** | 工程可维护性、精度、测试和产品完整性问题 |
| **发布结论** | **No-Go** | 不建议当前版本提交正式审核 |

**验证范围与限制**

- 已逐文件审查指定的 Core、App、Live Activity、AppHost、Xcode 工程、测试、Launch Kit、Wiki，并交叉检查根目录 README、工程生成脚本及相关截图。
- 实际运行现有 `.build/debug/LoafClockPackageTests.xctest`：**9/9 通过**。这是已有编译产物，不等同于重新编译当前源码。
- `Info.plist`、`WidgetInfo.plist`、`project.pbxproj` 语法检查通过；AppIcon 为 1024×1024、无 Alpha 通道。
- 重新执行 `swift test` 和无签名 iOS Release 构建的授权请求未成功。因此未独立验证 Release 构建、签名归档、真实 StoreKit Sandbox 交易、真机后台通知和超过八小时的 Live Activity。
- 以下区分确定性代码缺陷与条件性风险，不将尚未实测的情况描述为已经发生的崩溃或必然拒审。

---

# [P0 阻断]

## P0-01｜付费墙缺少订阅条款与隐私政策入口

**位置**

- `Sources/LoafClockApp/LoafClockViews.swift:635` — PaywallView
- `Sources/LoafClockApp/LoafClockViews.swift:653` — 年订与试用说明
- `Sources/LoafClockApp/LoafClockViews.swift:702` — Restore Purchases
- `Sources/LoafClockApp/LoafClockViews.swift:584` — SettingsView
- `docs/LAUNCH_KIT.md:81` — 上架检查清单

**触发条件：** 审核员打开付费墙或设置页面，检查自动续费订阅信息。

**问题与影响：**

- 没有 Privacy Policy 链接。
- 没有 Terms of Use / EULA 链接。
- 没有清晰说明订阅会自动续费，除非用户取消。
- 只有 `Cancel anytime in Apple Settings`，不足以完整解释续订和试用转付费机制。
- Launch Kit 上架清单也未包含上述合规检查。

已有 Restore 和 Manage Subscription，不能替代法律条款入口。

这是直接涉及 App Review Guidelines **3.1.2、5.1.1** 及自动续费订阅披露要求的拒审风险。

**修复建议：**

1. 付费墙和设置页增加可实际访问的 Privacy Policy、Terms of Use。
2. 若采用 Apple 标准 EULA，使用 `https://www.apple.com/legal/internet-services/itunes/dev/stdeula/`。
3. 明确展示订阅名称、周期、实际价格、试用结束后的收费、自动续费及取消方式。
4. 在 App Store Connect 补齐隐私政策 URL、EULA 信息和审核备注。
5. 使用可滚动布局，确保小屏及大字体情况下法律链接和 Restore 仍然可达。

**验收标准：** 不发起购买、不登录、不授予通知权限，也能访问两份法律文件并理解实际收费规则。

---

## P0-02｜StoreKit 冷启动权益依赖商品加载，已付费用户可能被错误锁回免费版

**位置**

- `Sources/LoafClockApp/StoreKitManager.swift:11`
- `Sources/LoafClockApp/StoreKitManager.swift:25`
- `Sources/LoafClockApp/StoreKitManager.swift:40`
- `Sources/LoafClockApp/StoreKitManager.swift:58`
- `Sources/LoafClockApp/BakeStore.swift:135`

**触发条件：**

1. 用户已购买 Lifetime 或有效年订。
2. 历史完成烘焙次数达到两次。
3. 断网冷启动、StoreKit 商品请求异常，或者启动后立即创建烘焙。

当前调用链为：

```text
currentTier = .free
    ↓
Product.products(...)
    ↓ 成功后
refreshEntitlements()
```

商品加载抛错时直接进入 `catch`，不会执行权益查询。即使本地存在可验证的购买交易，也没有机会正常恢复权益。

**影响：**

- 买断用户离线可能被错误要求重新购买。
- 正常联网情况下也存在启动瞬间误弹付费墙的窗口。
- `Transaction.updates` 不是已有权益初始化的可靠替代方案。
- 与“100% offline”及“重启保留 Pro 权益”的承诺冲突。

**修复建议：**

- 将商品目录加载和权益恢复彻底解耦。
- 启动时立即独立读取 `Transaction.currentEntitlements`。
- 将权益状态区分为 `.checking`、`.free`、`.annual`、`.lifetime`、`.unavailable`，禁止把尚未完成检查直接解释为免费。
- 回到前台时重新核对权益。
- 商品加载失败时保留已经验证的有效权益，不能清空权益作为错误兜底。
- 不使用未经验证的本地布尔值永久解锁订阅。

**验收标准：** 已购买买断的用户断网杀进程重启后，在本地交易可验证的情况下仍可创建第三次烘焙，且不闪现付费墙。

---

## P0-03｜试用资格判断不完整，可能向实际会立即付款的用户承诺免费试用

**位置**

- `Sources/LoafClockApp/StoreKitManager.swift:12`
- `Sources/LoafClockApp/StoreKitManager.swift:50`
- `Sources/LoafClockApp/LoafClockViews.swift:654`
- `Sources/LoafClockApp/LoafClockViews.swift:673`
- `AppHost/LoafClock.storekit:47`

**触发条件：**

- App Store Connect 忘记配置 Introductory Offer。
- 当前 storefront 没有对应优惠。
- 优惠改为付费折扣或不同试用周期。
- 用户购买、恢复、切换 Apple 账户后，仍使用之前查询的资格。

当前只检查：

```swift
isEligibleForTrial = await sub.isEligibleForIntroOffer
```

但**有资格享受推介优惠，不等于当前商品存在七天免费试用**。

UI 随后直接展示 `$0`、`Day 7`、`Start 7-Day Free Trial`。

**影响：** 可能造成错误收费预期、退款、投诉以及订阅误导性展示的审核风险。

**修复建议：**

同时满足以下条件才展示免费试用：

- 当前商品确实存在 `introductoryOffer`。
- `paymentMode == .freeTrial`。
- 当前用户有资格。
- 实际试用周期与展示一致，应根据 `period` 和 `periodCount` 生成文案。

购买、恢复、商品重新加载及账户状态变化后重新计算资格。无法确认时显示正常订阅价格，不宣传试用。

**验收标准：** 无优惠、已使用试用、七天免费、其他周期免费、付费推介优惠五种场景均显示真实条款。

---

## P0-04｜时间线允许生成已过期计划，且最后一步没有任何出炉提醒

**位置**

- `Sources/LoafClockApp/LoafClockViews.swift:81`
- `Sources/LoafClockApp/LoafClockViews.swift:163`
- `Sources/LoafClockApp/BakeStore.swift:135`
- `Sources/LoafClockApp/BakeStore.swift:253`
- `Sources/LoafClockCore/FermentationEngine.swift:102`
- `Sources/LoafClockCore/Models.swift:172`

**触发条件 A：目标出炉时间不足以完成全部流程。**

DatePicker 只限制目标时间不早于现在，没有限制倒推后的第一步不能早于现在。

按当前源码公式独立复算：

| 配方 | 室温 | 全流程 | 默认目标 +24h 时第一步开始 |
|---|---:|---:|---:|
| Classic | 16°C | 26h52m | **已过去 2h52m** |
| Classic | 22°C | 23h22m | 38 分钟后 |
| Classic | 30°C | 21h22m | 2h38m 后 |
| Whole Wheat | 16°C | 25h37m | **已过去 1h37m** |
| Gluten-Free | 22°C | 19h37m | 4h23m 后 |

更直接的复现：Classic、22°C，选择一小时后出炉，第一步将被安排在 **22 小时22分钟前**。

系统仍然把第一个未完成步骤当作当前步骤，显示归零倒计时，同时跳过已经过去的通知。

**触发条件 B：用户进入最后22分钟无盖烘烤后锁屏。**

通知调度只使用：

```swift
step.scheduledStart > Date()
```

最后一步结束后没有下一个步骤，因此没有任何对应 `targetBakeReady` 或最终 `scheduledEnd` 的通知。

**影响：**

- 用户创建的是不可执行的计划。
- 可能错过移除面包、关闭烤箱的时间。
- 作为计时器 App，最关键的最终提醒缺失属于核心功能阻断，而非 UI 瑕疵。

**修复建议：**

1. 提供统一的 `earliestReadyTime`，由实际步骤总时长计算。
2. 创建前校验第一步时间；不足时提供“从现在开始，自动调整出炉时间”。
3. 旧计划恢复时提供补录、重排或放弃选项。
4. 为最后一步增加独立、稳定 ID 的完成通知。
5. 每次顺延、Done Now、取消时同步重算或删除最终提醒。

**验收标准：** 任一正常新建计划均可执行；最后阶段锁屏、退出应用后仍能收到系统允许送达的出炉提醒。

---

## P0-05｜JSON 加载失败后可静默覆盖原始数据，造成不可逆数据丢失

**位置**

- `Sources/LoafClockApp/BakeStore.swift:11`
- `Sources/LoafClockApp/BakeStore.swift:48`
- `Sources/LoafClockApp/BakeStore.swift:227`
- `Sources/LoafClockApp/BakeStore.swift:235`
- `Sources/LoafClockApp/BakeStore.swift:239`

**触发条件：**

- 历史 JSON 损坏。
- 新版本增加不能缺省解码的字段。
- 修改枚举 rawValue。
- 文件暂时不可读、设备文件保护或磁盘异常。

当前读取与写入均使用 `try?`。

```text
旧 JSON 解码失败
    ↓
以默认空状态继续运行
    ↓
用户新增一条 Starter Log
    ↓
save() 覆盖原 JSON
    ↓
全部历史数据丢失
```

`.atomic` 只能保护一次写入过程，无法防止错误状态覆盖有效历史数据。

**影响：**

- 历史烘焙、照片引用、酵母记录、进度和免费次数可能全部丢失。
- App 没有服务器和账户，普通用户缺少恢复来源。
- 写入失败同样没有反馈，用户会误以为已经保存。

**修复建议：**

- 区分文件不存在、读取失败、解码失败、迁移失败。
- 增加持久化 schemaVersion 和显式迁移策略。
- 解码失败时保留原文件并进入恢复模式，禁止自动用空状态覆盖。
- 保留最近一次成功快照。
- 写入失败必须反馈，并支持重试；只有成功提交后才确认保存。

**验收标准：** 注入损坏 JSON、缺字段 JSON、磁盘写入失败后，原始数据仍可恢复，且 UI 不会误报保存成功。

---

# [P1 高危]

## 一、发酵算法、状态机与通知

### P1-01｜高温条件下展示的一发时间与实际排程相差最多一小时

**位置：** `Sources/LoafClockCore/FermentationEngine.swift:16`、`Sources/LoafClockCore/FermentationEngine.swift:42`、`Sources/LoafClockApp/LoafClockViews.swift:164`

**触发：** 选择高温和四次折叠配方。

当前计算：

```swift
let remainingBulk = max(60, bulkTotal - foldPhaseTotal)
```

四次折叠固定120分钟，再强制至少60分钟静置，实际一发最低180分钟。

| 场景 | Planner 展示 | 实际折叠＋静置 | 偏差 |
|---|---:|---:|---:|
| Classic 30°C | 150 分钟 | 180 分钟 | +30 分钟 |
| Whole Wheat 30°C | 120 分钟 | 180 分钟 | +60 分钟 |

**影响：** 用户基于错误的一发估算安排时间，高温下可能进一步造成发酵过度。

**修复：** 将一发估算和步骤拆分合并为单一计算结果。若业务必须保留60分钟静置，则估算值也必须应用相同下限；否则动态压缩折叠间隔或次数。

---

### P1-02｜`+15m` 会移动已经开始的步骤，破坏实际时间语义

**位置：** `Sources/LoafClockCore/FermentationEngine.swift:120`、`Sources/LoafClockCore/FermentationEngine.swift:124`、`Sources/LoafClockApp/BakeStore.swift:150`

**触发：**

```text
10:00 开始当前步骤
10:10 点击 +15m
原定 10:00–10:30 → 10:15–10:45
再次点击 +15m     → 10:30–11:00
```

明明已经进行了10分钟，模型却把当前步骤重新安排到了未来，通知调度甚至可能重新发送该步骤的开始提醒。

此外，若已超时30分钟，点击一次 `+15m` 后仍然超时15分钟，与 Launch Kit 的迟到救场场景不完全一致。

**影响：** 历史开始时间失真、重复提醒、实际一发时长无法正确统计。

**修复：** 引入 `plannedStart`、`actualStart`、`effectiveEnd`，区分尚未开始、进行中和已超时状态。明确 `+15m` 是延长原截止时间，还是从现在重新计时，并使按钮文案与规则一致。

---

### P1-03｜Done Now 缺少幂等性，最后一步完成时间与累计偏移错误

**位置：** `Sources/LoafClockCore/FermentationEngine.swift:132`、`Sources/LoafClockCore/FermentationEngine.swift:139`、`Sources/LoafClockApp/BakeStore.swift:157`、`Sources/LoafClockCore/Models.swift:185`

**触发：**

- 连续快速点击 Done Now。
- 已完成的 Session 再次收到完成命令。
- 每一步都偏移不足一分钟。
- 最后一步实际提前或晚点完成。

**影响：**

- 快速重复点击可能跳过多个步骤。
- 对已完成 Session 再调用完成方法，会再次累加 `completedBakesCount`。
- 每次分别四舍五入再累计会产生偏差，例如连续十次晚29秒，实际累计晚4分50秒，显示偏移却可能仍为0。
- 最后一步不进入后续重排分支，实际结束偏差没有计入。
- 最终 `estimatedReadyTime` 仍读取计划结束时间。

**修复：** 完成命令携带 `sessionID + stepID`，仅允许匹配当前步骤的命令执行；计数只在未完成变为完成时增加。偏移基于最终有效时间与原始目标的秒级差值计算，展示时再统一取整。

---

### P1-04｜跨天时间线不显示日期，尚未开始也显示进行中

**位置：** `Sources/LoafClockCore/Models.swift:172`、`Sources/LoafClockApp/LoafClockViews.swift:260`、`Sources/LoafClockApp/LoafClockViews.swift:270`、`Sources/LoafClockApp/LoafClockViews.swift:334`

**触发：** 默认24小时计划、长时间冷藏，或目标时间设置在两天后。

**影响：**

- 当前步骤仅按未完成判断，不检查 `scheduledStart`。
- 等待开始时间和真正发酵时间被合并为一个倒计时。
- 全部时间使用 `.omitted` 省略日期，无法判断是今天、明天还是后天。
- 用户可以在步骤尚未开始前直接 Done Now。

**修复：** 使用 `scheduled / active / overdue / completed` 状态机；显示 Today、Tomorrow、具体日期和最终出炉时间；未开始时显示 Starts in，而不是 Ends in。

当前用绝对秒数推进时长本身不等于跨日算法错误，但应补跨午夜、夏令时切换、跨时区和系统时间调整的测试。

---

### P1-05｜Live Activity 未处理系统8小时上限，默认冷藏流程已经超限

**位置：** `Sources/LoafClockApp/BakeStore.swift:266`、`Sources/LoafClockApp/BakeStore.swift:284`、`Sources/LoafClockApp/BakeStore.swift:289`、`Sources/LoafClockCore/Models.swift:76`、`Sources/LoafClockApp/LiveActivity/LoafBakeLiveActivityView.swift:28`

**触发：** 进入默认12小时冷藏，或者选择最长24小时冷藏后锁屏。

**影响：**

- 常规 Live Activity 最长活跃约8小时，结束后锁屏最多还可能保留约4小时。
- 保留不等于继续实时活跃。
- `staleDate` 不能延长系统生命周期，也不会自动推进至下一步骤。
- 当前没有超限降级、活动恢复或失效状态展示。
- 即使系统禁用了 Live Activities，主页面依旧显示 `Live on Lock Screen`。

**修复：**

- 对长步骤采用本地通知兜底。
- 活动展示明确区分有效、过期、不可用。
- 回到前台时检查已有活动和当前 Session，再决定更新或重新创建。
- 产品说明明确锁屏实时活动受系统时限限制。
- 不依赖后台定时任务保证精准续建活动。

**发布验收：** 必须完成真实超过8小时的冷藏测试，而非仅验证模拟器短时截图。

---

### P1-06｜Live Activity 每次全量结束再创建，并发重入可能产生重复或状态错乱

**位置：** `Sources/LoafClockApp/BakeStore.swift:268`、`Sources/LoafClockApp/BakeStore.swift:269`、`Sources/LoafClockApp/BakeStore.swift:287`、`Sources/LoafClockApp/LiveActivity/LoafBakeAttributes.swift:29`

**触发：** 连点 `+15m`、随后 Done Now、取消、新建，或通知授权回调同时触发同步。

当前每次都：

```text
Task
→ 枚举全部 Activity
→ await end()
→ Activity.request()
```

`@MainActor` 不会消除跨 `await` 的逻辑重入。

**影响：** 可能出现活动闪烁、重复创建、旧任务覆盖新状态、触发系统创建限制。`try? Activity.request()` 还会吞掉创建失败原因。

**修复：**

- 为活动增加 Session ID 映射。
- 同一 Session 使用 `activity.update(...)`，仅在真正结束或替换时调用 `end()`。
- 用串行协调器、递增版本号及提交前状态检查保证最新请求获胜。
- 捕获错误并展示可靠的降级状态。

---

### P1-07｜通知全量清空重建，授权和生命周期缺少闭环

**位置：** `Sources/LoafClockApp/BakeStore.swift:56`、`Sources/LoafClockApp/BakeStore.swift:125`、`Sources/LoafClockApp/BakeStore.swift:248`、`Sources/LoafClockApp/BakeStore.swift:261`、`AppHost/LoafClockAppEntry.swift:5`

**触发：**

- 用户拒绝通知后，在系统设置重新开启。
- App 前台停留到提醒时刻。
- 重启恢复已保存计划。
- 快速顺延、取消或切换计划。

**影响：**

- `removeAllPendingNotificationRequests()` 清除整个 App 的待发送通知。
- 不区分已拒绝和未询问，重复点击授权按钮不会重新弹出系统授权框。
- 前台没有配置通知委托进行提醒展示。
- 冷启动只读取权限，未重新核对实际 pending requests。
- `center.add(req)` 不检查失败。
- 取消后已送达的旧通知仍可能保留。
- 如果用户不逐步点击完成，通知会继续按日程推进，但 App 当前步骤仍停留在旧步骤。

**修复：** 建立按 `sessionID.stepID.event` 命名的通知调度器，按差异增删；处理调度错误；前台恢复时核对授权和请求；拒绝后引导系统设置；按产品规则清理已送达通知，统一通知与步骤推进策略。

---

### P1-08｜新建计划可以无确认覆盖正在进行的烘焙

**位置：** `Sources/LoafClockApp/BakeStore.swift:135`、`Sources/LoafClockApp/BakeStore.swift:145`、`Sources/LoafClockApp/LoafClockViews.swift:36`、`Sources/LoafClockApp/LoafClockViews.swift:185`

**触发：** 烘焙进行中回到 Plan 再点 Build，或在 Crumb Log 点击 Bake Again。

**影响：**

- 旧进度直接丢失。
- 旧计划通知和 Live Activity 被替换。
- 旧计划没有归档。
- `startBake` 返回 Void，界面通过旧 `activeSession != nil` 判断成功，可能在付费拦截时仍错误跳转。

**修复：** 创建计划返回明确结果，如 `.started`、`.requiresUpgrade`、`.requiresReplacementConfirmation`、`.invalidSchedule`。未完成计划必须经过确认才能替换，只有 `.started` 才切换页面。

---

## 二、StoreKit 2 与审核风险

### P1-09｜购买、恢复和权益监听存在并发竞态，可能误报解锁成功

**位置：** `Sources/LoafClockApp/StoreKitManager.swift:89`、`Sources/LoafClockApp/StoreKitManager.swift:104`、`Sources/LoafClockApp/StoreKitManager.swift:112`、`Sources/LoafClockApp/StoreKitManager.swift:131`、`Sources/LoafClockApp/StoreKitManager.swift:145`

**触发：** 商品加载、购买、Restore、`Transaction.updates` 同时发生。

**影响：**

- 多条异步路径共享一个 `isLoading`，先结束的任务可能提前解除其他任务的加载状态。
- Restore 按钮没有统一禁用，方法内部也没有防重入。
- 多次 `refreshEntitlements()` 可能按不同顺序完成并提交不同快照。
- 购买成功后先 `finish()`，再刷新权益，无条件返回 `true` 和 `Unlocked Pro!`，没有确认最终权益是否交付。
- Restore 后付费墙不自动关闭，用户仍可能继续点击购买。

**修复：** 使用独立的商品状态、交易操作状态和权益状态；购买与 Restore 实现单飞互斥；权益刷新合并或版本化；验证并交付权益后再 finish；只有确认 Pro 生效才报告解锁成功并关闭付费墙。

---

### P1-10｜订阅过期、退款及买断与年订共存处理不完整

**位置：** `Sources/LoafClockApp/StoreKitManager.swift:131`、`Sources/LoafClockApp/StoreKitManager.swift:135`、`Sources/LoafClockApp/StoreKitManager.swift:145`、`Sources/LoafClockApp/LoafClockViews.swift:660`

**触发：**

- App 长时间运行，订阅到期。
- 用户退款、撤销购买、切换账户。
- 已订阅年付的用户通过其他设备或状态异常路径购买 Lifetime。

**影响：**

- 只依赖初始化、购买和交易更新，缺少前台权益对账。
- Lifetime 优先返回会隐藏可能仍在续费的年订。
- 购买非消耗型买断不会自动取消 Apple 自动续费订阅。
- `zero recurring fees` 在存在旧订阅时可能造成误解。

**修复：** 分别维护 Lifetime 所有权和年订状态；前台及交易变化时重新核验。采用 StoreKit 的订阅状态处理宽限期等情况，不应单纯用本地到期时间粗暴覆盖有效权益。购买买断前提示已有订阅不会自动取消，并提供管理入口。

---

### P1-11｜商品获取失败后仍显示美元占位价格和开发者调试信息

**位置：** `Sources/LoafClockApp/StoreKitManager.swift:13`、`Sources/LoafClockApp/StoreKitManager.swift:45`、`Sources/LoafClockApp/StoreKitManager.swift:60`、`Sources/LoafClockApp/StoreKitManager.swift:68`、`Sources/LoafClockApp/StoreKitManager.swift:80`

**触发：** App Store Connect 商品未配置、商品未返回、网络异常、用户处于非美国 storefront。

**影响：**

- 付费墙继续展示硬编码的 `$19.99` 和 `$29.99`。
- 商品不存在时购买按钮仍可用。
- 正式版用户可能看到：

```text
Configure LoafClock.storekit in Xcode Scheme to test purchases.
```

这是明显的未完成产品痕迹，存在 Guideline **2.1 App Completeness** 风险。

**修复：** 独立维护两个商品的加载状态，只有商品实际可用时才显示对应本地化价格并启用购买；缺失时提供重试和恢复购买。开发诊断限制在 DEBUG，正式版提供用户可理解的错误说明。

---

### P1-12｜Pro 商品承诺与实际权益不一致，订阅持续价值表达不足

**位置：** `Sources/LoafClockCore/EntitlementPolicy.swift:9`、`Sources/LoafClockCore/EntitlementPolicy.swift:20`、`Sources/LoafClockApp/BakeStore.swift:187`、`Sources/LoafClockApp/LoafClockViews.swift:570`、`AppHost/LoafClock.storekit:13`

**触发：** 审核员或付费用户核对 Pro 功能。

| 宣传或定义 | 实际实现 |
|---|---|
| 自定义预设 Custom Presets | 没有持久化自定义配方库 |
| 无限切面复盘档案 | 写入日志没有独立权益限制 |
| Pro 专属 Bake Again | 免费用户在额度内也可以使用 |
| 两次完整免费烘焙 | 仅按完成次数计数，取消或替换未完成计划不计入 |
| 无限灵动岛时间线 | 系统存在 Live Activity 生命周期限制 |

**影响：** 在未实现的商品能力上收费存在误导性风险。当前付费差异主要集中于创建次数限制，年订的长期持续价值也需要论证，并非提供自动续费商品就自然满足 3.1.2(a)。

**修复：**

- 明确免费与 Pro 的可执行权益矩阵，并由统一策略控制。
- 实现配方持久化、自定义命名、复刻和长期复盘等实际付费能力，或者删除尚未实现的宣传。
- 保持用户自己的历史数据可读、可导出。
- 若近期无法建立持续订阅价值，优先考虑只发布买断版本。

---

## 三、数据、照片与复盘

### P1-13｜原图在主线程解码、压缩和加载，存在显著内存峰值与卡顿风险

**位置：** `Sources/LoafClockApp/PhotoStorage.swift:20`、`Sources/LoafClockApp/PhotoStorage.swift:42`、`Sources/LoafClockApp/BakeStore.swift:174`、`Sources/LoafClockApp/LoafClockViews.swift:513`、`Sources/LoafClockApp/LoafClockViews.swift:546`

**触发：** 导入高分辨率照片，连续记录多张照片，快速滚动历史日志。

当前链路：

```text
PhotosPicker → 完整 Data → UIImage → JPEG 编码
                                  ↓
                     SwiftUI body 同步读取原始照片
```

48MP 图片按4字节/像素计算，单个完整解码缓冲区理论上约 **183 MiB**，还未计入原始 Data、编码缓冲和其他图片。

`.frame(width: 64, height: 64)` 只是控制显示尺寸，不会保证原图以64像素解码。

**影响：** 主线程卡顿、滚动掉帧、低内存设备被 Jetsam 终止的风险。

**修复：**

- 优先使用文件型 Transferable，减少完整原始 Data 驻留。
- 使用 ImageIO 在解码阶段降采样。
- 原图长边限制在合理范围，单独生成列表缩略图。
- 后台执行磁盘操作和转码，使用有限容量缩略图缓存。
- 使用真实大图与低内存设备进行 Instruments 验证。

---

### P1-14｜照片异步选择竞态、静默保存失败和孤儿文件

**位置：** `Sources/LoafClockApp/LoafClockViews.swift:368`、`Sources/LoafClockApp/LoafClockViews.swift:379`、`Sources/LoafClockApp/LoafClockViews.swift:471`、`Sources/LoafClockApp/PhotoStorage.swift:29`、`Sources/LoafClockApp/BakeStore.swift:194`

**触发：**

- 连续选择照片 A、B，A 较晚完成。
- 选完照片立刻保存。
- 取消编辑后重新打开表单。
- 照片写入成功但 JSON 写入失败。

**影响：**

- A 可能覆盖用户最后选择的 B。
- 尚未完成加载时保存，可能丢照片。
- 迟到的异步任务可能污染下一条记录。
- JPEG 转码失败时，原始数据仍被写入 `.jpg`，格式和扩展名可能不匹配。
- 照片写入与 JSON 没有一致性保障，也没有孤儿清理。

**修复：** 使用 `.task(id:)` 或可取消任务并校验选择标识；加载中禁用保存；失败时明确提示；只保存验证成功的编码格式。以临时照片、状态提交、失败回滚实现一致性，并补充孤儿文件清理。

---

### P1-15｜Crumb Log 将理论估算冒充实际发酵时长，无法真实复刻

**位置：** `Sources/LoafClockApp/BakeStore.swift:187`、`Sources/LoafClockApp/BakeStore.swift:198`、`Sources/LoafClockCore/Models.swift:223`、`Sources/LoafClockApp/LoafClockViews.swift:562`、`Sources/LoafClockApp/LoafClockViews.swift:570`

**触发：** 一发期间使用多次顺延，实际晚60分钟后完成，并保存复盘记录。

当前实现重新调用：

```swift
FermentationEngine.estimatedBulkMinutes(...)
```

然后存入 `actualBulkMinutes`。

**影响：**

- 理论300分钟、实际360分钟，日志仍可能记录300分钟。
- 用户无法通过历史数据校准发酵。
- `loafCount` 只用于配料展示，没有进入 Session 或复盘记录。
- Bake Again 仅使用配方和温度，重新默认设置24小时目标，并非完整复刻。
- 同一已完成 Session 可以重复保存多条日志。

**修复：** 保存实际阶段起止时间、理论时长、实际时长、调整记录、份数及源 Session ID。无法可靠获得实际时间时明确标记“估算”，不要写入 actual 字段冒充实测。

---

### P1-16｜“所有数据备份”和“照片永不离开设备”的承诺不准确

**位置：** `Sources/LoafClockApp/BakeStore.swift:208`、`Sources/LoafClockApp/BakeStore.swift:216`、`Sources/LoafClockApp/LoafClockViews.swift:614`、`Sources/LoafClockApp/LoafClockViews.swift:617`、`Sources/LoafClockApp/PhotoStorage.swift:9`、`docs/LAUNCH_KIT.md:59`

**触发：** 用户导出 JSON、换机、删除后重新安装，或开启系统 iCloud 设备备份。

**影响：**

- JSON 只保存照片文件名，不包含照片本身。
- 没有导入恢复功能。
- `ShareLink` 分享的是 JSON 字符串，不是具有完整附件的备份包。
- Documents 下的数据默认可能被系统设备备份包含。
- 界面直接承诺照片 `never leave your iPhone` 过于绝对。

这不代表当前 App 一定不能申报 `Data Not Collected`；系统备份与开发者收集数据不是同一件事，但隐私表述必须准确。

**修复：**

- 明确写成“不向开发者服务器上传，系统备份及用户主动分享除外”。
- 若仅导出结构化数据，改为“Export Log Metadata (JSON)，不含照片”。
- 若承诺完整备份，提供包含 JSON、照片及版本清单的归档文件和恢复入口。
- 导出失败必须提示，不能返回空字符串冒充成功。

---

# [P2 建议]

## P2-01｜Widget Extension 依赖整个 LoafClockUI，扩展安全边界不清晰

**位置：** `Package.swift:19`、`LoafClock.xcodeproj/project.pbxproj:145`、`LoafClock.xcodeproj/project.pbxproj:335`、`AppHost/LoafClockWidgetBundle.swift:1`

**触发：** 扩展构建、归档检查，或后续在 UI 模块增加只允许主应用调用的 UIKit API。

**影响：** Widget 依赖的模块同时包含 StoreKitManager、通知调度、照片存储和完整页面，扩大扩展 API 审计范围，增加后续引入扩展不可用 API 的风险。不能仅凭现有配置认定当前必然编译失败。

**修复：** 将共享 Attributes 和 Widget View 拆为独立模块，Widget 仅依赖必要代码；确认扩展及其共享库启用 `APPLICATION_EXTENSION_API_ONLY = YES`，并通过 Release Archive 验证。

---

## P2-02｜签名配置未完成，版本号存在双重事实来源

**位置：** `LoafClock.xcodeproj/project.pbxproj:261`、`LoafClock.xcodeproj/project.pbxproj:299`、`LoafClock.xcodeproj/project.pbxproj:344`、`AppHost/Info.plist:19`、`AppHost/WidgetInfo.plist:19`、`docs/wiki/README.md:44`

**触发：** 第一次正式归档、上传 TestFlight 或版本升级。

**影响：** 当前仓库没有配置实际 Development Team。两个 plist 又直接写死 `1.0.0` 和 `1`，后续只修改工程的 Marketing Version 或 Build Number 可能不会反映到最终 Bundle。

**修复：** 使用统一 `.xcconfig` 管理团队、Bundle ID 和版本；两个 plist 使用 `$(MARKETING_VERSION)`、`$(CURRENT_PROJECT_VERSION)`；上传前检查归档中 App 和 appex 的实际签名、版本及标识。

**注意：** 这是发布操作的硬性前置条件，当前未完成，不代表代码本身存在签名漏洞。

---

## P2-03｜工程生成脚本会覆盖人工修复

**位置：** `scripts/generate_xcode_project.py:168`、`scripts/generate_xcode_project.py:479`、`scripts/generate_xcode_project.py:516`、`scripts/generate_xcode_project.py:588`、`scripts/generate_xcode_project.py:672`

**触发：** 开发者按照 Launch Kit 在 Xcode 修改 Team、Bundle ID 或扩展设置后再次执行生成脚本。

**影响：** 脚本整体重写工程和 Scheme，人工修复可能丢失，包括签名、测试配置和扩展安全配置。

**修复：** 将可变配置移入不被覆盖的 `.xcconfig`，模板只引用配置文件；工程生成后增加自动差异检查。

---

## P2-04｜核心测试全部通过不代表已覆盖 App 可靠性

**位置：** `Package.swift:24`、`Tests/LoafClockCoreTests/LoafClockCoreTests.swift:35`、`Tests/LoafClockCoreTests/LoafClockCoreTests.swift:109`、`LoafClock.xcodeproj/xcshareddata/xcschemes/LoafClock.xcscheme:30`

**触发：** 使用 Wiki 的9/9作为发版依据。

**影响：**

现有测试 Target 只依赖 Core，Scheme 的 `Testables` 为空。

目前没有自动测试覆盖：

- StoreKit 购买、恢复、失效、断网冷启动。
- 通知调度与取消。
- 完整 `PersistedAppState` 及损坏文件恢复。
- 照片真实读写与内存压力。
- 多次顺延、快速连点、最终完成幂等性。
- Live Activity 生命周期及 Widget 集成。

**修复：** 增加 App 层测试 Target，通过可注入 Clock、StoreKit 客户端、通知调度器、Activity 客户端和存储接口进行状态机测试，并将测试加入共享 Scheme。

---

## P2-05｜数值转换缺少边界校验，异常持久化输入可能触发运行时崩溃

**位置：** `Sources/LoafClockCore/FermentationEngine.swift:43`、`Sources/LoafClockCore/FermentationEngine.swift:64`、`Sources/LoafClockCore/BakerMath.swift:71`、`Sources/LoafClockApp/LoafClockViews.swift:562`

**触发：** 异常但可解码的超大数值、未来导入功能、不受 UI Slider 限制的调用。

**影响：** `Int(Double)` 在非有限值或越界时可能触发运行时错误。当前 UI 限制减少了正常触发机会，但模型和解码层没有对应不变量检查。

**修复：** 在模型构造和解码边界验证 `isFinite`、温度、含水率、冷藏时间及份数范围，拒绝非法数据后再进行整数转换。

---

## P2-06｜用户偏好没有及时持久化，温度单位前后不一致

**位置：** `Sources/LoafClockApp/LoafClockViews.swift:137`、`Sources/LoafClockApp/LoafClockViews.swift:157`、`Sources/LoafClockApp/BakeStore.swift:278`、`Sources/LoafClockCore/FermentationEngine.swift:64`、`Sources/LoafClockApp/LoafClockViews.swift:562`

**触发：** 切换摄氏/华氏、g/cups 后直接退出；或在美区默认华氏状态下查看发酵详情和历史。

**影响：** 单位切换没有直接触发保存，重启后可能恢复旧设置；计划页以华氏显示，Live Activity、步骤说明和日志仍固定摄氏。

**修复：** 偏好变化直接持久化，使用统一 TemperatureFormatter。不要将本应动态格式化的温度永久拼接到步骤文案中。

---

## P2-07｜付费墙文案、布局与主动升级入口存在体验及审核隐患

**位置：** `Sources/LoafClockApp/LoafClockViews.swift:45`、`Sources/LoafClockApp/LoafClockViews.swift:595`、`Sources/LoafClockApp/LoafClockViews.swift:641`、`Sources/LoafClockApp/LoafClockViews.swift:648`

**触发：** 用户未完成任何烘焙就从 Settings 主动升级；使用小屏、横屏或辅助功能大字体。

**影响：**

- 始终显示 `You've completed your 2 free bakes`，即便实际为0次。
- 设置页 dismiss 后立即弹出另一个 Sheet，存在展示时序风险。
- 固定 VStack 没有 ScrollView，增加法律文案后更容易溢出。

**修复：** 根据剩余次数和入口动态生成文案；使用统一 Sheet 路由器；引入可滚动布局并测试最大辅助字体和横屏。

---

## P2-08｜美制换算精度及 Gluten-Free 配方说明容易造成误解

**位置：** `Sources/LoafClockCore/BakerMath.swift:23`、`Sources/LoafClockCore/BakerMath.swift:44`、`Sources/LoafClockCore/BakerMath.swift:54`、`Sources/LoafClockCore/BakerMath.swift:71`、`Sources/LoafClockCore/Models.swift:87`

**触发：** 用户使用杯量制作无麸质配方，或者直接使用默认普通酸面团酵种。

**影响：**

- 不同面粉混合物统一使用120g/cup，未体现实际密度差异。
- 以四分之一杯取整，对小用量酵种误差明显。
- Gluten-Free 配方仍显示通用的 `Active Sourdough Starter`，没有明确要求无麸质酵种。
- 对严格避麸质用户存在误导可能。

**修复：** 标明 cups 为近似换算，建议精确烘焙使用克重；为不同原料独立配置换算；无麸质配方明确要求无麸质酵种并提示交叉接触风险，不承诺食品安全结果。

---

## P2-09｜Launch Kit 和 Wiki 将本地演示、真实沙盒和产品能力混在一起

**位置：** `docs/LAUNCH_KIT.md:30`、`docs/LAUNCH_KIT.md:34`、`docs/LAUNCH_KIT.md:57`、`docs/LAUNCH_KIT.md:87`、`docs/wiki/README.md:30`、`docs/wiki/README.md:41`、`Sources/LoafClockApp/BakeStore.swift:75`

**触发：** 按照现有材料制作 App Store 截图、短视频或向审核员说明功能。

**影响：**

| 文档承诺或暗示 | 实际情况 |
|---|---|
| Dynamic Island + 一键顺延 | 顺延按钮只存在于 App 内，Widget 没有交互按钮或 AppIntent |
| 完整灵动岛烘焙过程 | 未覆盖8小时限制和跨阶段自动更新 |
| 本地 StoreKit 沙盒实测 | Xcode `.storekit` 本地测试不等于连接 App Store Connect 的 Sandbox |
| 真实截图验证完整业务 | DEBUG 可直接注入模拟 Session、日志、免费次数和通知授权状态 |
| 前后酵母照片对比截图 | 当前 `qa_screenshots/03_starter.png` 展示了倍率对比，但没有实际照片 |
| 完成产品验证 | 现有证据主要是核心测试和模拟器视觉展示 |

所有现有截图为1206×2622，且工程同时声明支持 iPhone 和 iPad。不能直接把当前截图集视为完整提交素材。

**修复：** 分离本地演示、Sandbox 验证、TestFlight 真机验证和正式发布检查清单；明确按钮在 App 内使用，或者真正实现 Live Activity 交互。按 App Store Connect 当前要求补齐设备尺寸素材。

---

# 发布前强制回归清单

以下场景建议作为下一轮审核的硬性验收条件，而不是普通 QA 建议。

| 测试场景 | 预期结果 | 当前判定 |
|---|---|---|
| Classic 16°C，默认 +24h | 提示调整最早可出炉时间 | **失败** |
| Classic 30°C / Whole Wheat 30°C | 估算和排程一发完全一致 | **失败** |
| 目标为过去或一小时后 | 禁止静默生成不可执行计划 | **失败** |
| 连续 `+15m` 十次 | 不改写已发生时间，不重复提醒 | **失败** |
| 步骤超时30分钟后顺延 | 明确显示超时及新截止时间 | **失败** |
| Done Now 连点及重复完成 | 不跳步骤、不重复计费额度 | **失败** |
| 最后一步锁屏等待 | 收到最终出炉提醒 | **失败** |
| 取消后检查 pending/delivered | 无残留相关提醒 | **不完整** |
| 12小时、24小时冷藏 | 活动过期后有可靠降级 | **失败** |
| 跨午夜及美国夏令时 | 时长准确，日期清晰 | **未覆盖** |
| 已买断用户断网冷启动 | 无误锁、无误弹付费墙 | **失败路径存在** |
| 无试用优惠但有推介资格 | 不展示免费试用 | **失败** |
| 订阅退款、到期、宽限期 | 权益与 StoreKit 保持一致 | **未覆盖** |
| 购买与 Restore 并发 | 不重入、不误报成功 | **未覆盖** |
| 损坏 JSON 后新增记录 | 保留旧文件并允许恢复 | **失败** |
| 大图连续导入和滚动 | 无明显主线程阻塞或异常内存峰值 | **未验证** |
| 导出后换机恢复照片 | 能还原，或明确说明不支持 | **失败** |
| Release Archive + 真机安装 | 主 App、Widget、签名全部正常 | **未验证** |
| ASC Sandbox 真实交易 | 年订、试用、买断、恢复均通过 | **未验证** |

表中“失败”包含可由源码确定的逻辑缺陷，不代表所有场景均已在真机执行。

---

# 建议修复顺序

| 优先批次 | 修复范围 | 放行条件 |
|---|---|---|
| 第一批 | P0-04、P1-01 至 P1-08 | 时间线、最终提醒、顺延和生命周期可信 |
| 第二批 | P0-01 至 P0-03、P1-09 至 P1-12 | 订阅合规、权益正确、交易状态一致 |
| 第三批 | P0-05、P1-13 至 P1-16 | 数据可恢复、照片内存受控、复盘真实 |
| 第四批 | 工程隔离、签名、自动化测试、文档 | Release Archive 与真机验证通过 |

**审核依据：**

- [Apple App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- [Apple 自动续费订阅要求](https://developer.apple.com/app-store/subscriptions/)
- [Apple ActivityKit — Displaying live data with Live Activities](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities)
- [StoreKit — Transaction.currentEntitlements](https://developer.apple.com/documentation/storekit/transaction/currententitlements)
- [Apple App Privacy Details](https://developer.apple.com/app-store/app-privacy-details/)

---

# 最终结论：No-Go

| 发布阶段 | 结论 |
|---|---|
| 内部原型演示 | Go |
| 开发者内部 TestFlight | Conditional-Go，仅限缺陷验证 |
| 外部 TestFlight 用户招募 | No-Go，先修复核心计时和数据可靠性 |
| App Store 正式提交 | **No-Go** |
| 正式开启付费交易 | **No-Go** |

当前最严重的问题不是打磨程度，而是**计时器不能保证生成可执行的计划、最后一步缺少提醒、已购买用户可能被错误锁定、免费试用承诺可能与实际收费不符，以及历史数据存在不可逆覆盖路径**。

在5项 P0 全部关闭、关键 P1 完成修复，并取得真实 StoreKit Sandbox、长时间真机烘焙和 Release Archive 验证证据之前，不应将当前版本认定为可发布 MVP。