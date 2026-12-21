Read everything relevant (core, app, LiveActivity, AppHost, pbxproj, scheme, storekit config, tests, docs). `swift test` couldn't run (escalation declined + read-only sandbox), so findings are static-analysis with reasoning; the two `docs/reviews/*.md` are empty stubs.

# LoafClock 红队审查报告

## 总体判断
工程结构干净、模块切分合理、算法确定性可测，但存在 **1 个几乎必然导致 App Store 拒审的合规缺口**、**1 个可复现的“倒推落到过去”逻辑漏洞**，以及 **一个把“2 次免费付费墙”直接架空的变现漏洞**。当前状态**不具备付费上线条件**。

---

## [P0 阻断]（未修复不得提审/上线）

### P0-1 · 订阅付费墙缺 EULA(ToS) 与隐私政策链接 → Guideline 3.1.2 必拒
- 位置：`Sources/LoafClockApp/LoafClockViews.swift:653-661`（仅展示价格/周期），`:702-706`（仅有 Restore，无条款链接）；全仓库无任何 Privacy Policy / Terms URL（`find` 无命中）。
- 依据：3.1.2 要求自动续订页面同时给出 **标题、周期、价格、Terms of Use(EULA) 与 Privacy Policy 的链接**。缺链接是常见直接拒审项。
- 复现路径：`LoafClockRootView` → `showPaywall=true` → `PaywallView`（`LoafClockViews.swift:45-48, 635-718`），页面内无任何条款/隐私入口。
- 修复：在价格块内加可点 `Link`（EULA 用 Apple 标准 EULA 或自建 ToS）与 `Privacy Policy` `Link`；补一句自动续订说明（“订阅将自动续订，可在设置中取消”）。

### P0-2 · 倒推时间线可整段落入过去（无最小前置时长校验）
- 位置：`Sources/LoafClockCore/FermentationEngine.swift:102-108`（`cursor = targetBakeReady - totalMinutes`，无 `cursor >= now` 校验）；UI 仅 `LoafClockViews.swift:163` 的 `in: Date()...` 限制“日期≥现在”，**不限制“提前量不足”**。
- 数据：Classic Country 默认总时长 ≈ 240+30+120+180+25+720+45+20+22 = **1402 min ≈ 23.4h**（`Models.swift:68-96` + `FermentationEngine.swift:46-100`）。
- 复现路径：Plan 页把 “Bread Ready By” 设为 now+2h → `Feed Starter` 起点落在约 21h 前；当前步倒计时被 `max(0, …)` 钳到 `00:00`（`LoafClockViews.swift:270`）；过去步不会被排通知（`BakeStore.swift:253` 仅 `scheduledStart > Date()`）；Live Activity `stepEndTime` 在过去 → `timerInterval: Date()...max(Date(), stepEndTime)` 恒为 `00:00`（`LoafBakeLiveActivityView.swift:28,60,70`）。整套时间线不可用且静默失败。
- 修复：由算法导出 `minimumLeadMinutes`，在 `startBake` 前校验 `target >= now + total`；不足则禁用按钮并给出“最早可行出炉时间”或回推到 `now` 并提示已压缩。

---

## [P1 高危]

### P1-1 · `+15m Later` 在“迟到 >15 分钟”时形同失效（正是卖点场景）
- 位置：`FermentationEngine.shiftRemainingSteps`（`Fe fermentationEngine.swift:120-129`）以 `scheduledStart` 为基准平移；倒计时 `max(0,…)`（`LoafClockViews.swift:270,292-297`）。
- 复现路径：某折叠步计划 12:00 结束，实际 12:20 才点 `+15m` → 新结束时间 = 12:15（仍在过去）→ 倒计时仍 `00:00`，需要点两次才“动”。营销文案“ran 20 minutes late … tap +15m”不成立（`docs/LAUNCH_KIT.md:52,71`）。
- 修复：平移基准改为 `max(now, currentStart)`，或当前步结束时间从 `now` 起算；或在超期时引导到 Done Now。

### P1-2 · 灵动岛不会自动推进到下一步（stale，无 update）
- 位置：`BakeStore.syncNotificationsAndLiveActivity`（`BakeStore.swift:266-293`）只 end+重建**当前单步**活动，`staleDate: step.scheduledEnd`；无任何 `Activity.update` / 边界触发。
- 复现路径：开始烘焙→锁屏→不打开 App 等该步结束 → 灵动岛停留在旧步骤并显示 `00:00`，永不切到下一步。与 README `:6`“灵动岛倒计时自动联动顺延”不符（仅用户手动操作时才同步）。
- 修复：在每步边界重建/`update` 活动（后台任务/通知 action），或让活动承载整条时间线，或改用 push-to-update。

### P1-3 · 前台时本地通知不弹横幅（通知形同失效）
- 位置：`BakeStore.swith…requestNotificationPermission` 之外全仓库无 `UNUserNotificationCenterDelegate`（`BakeStore.swift:248-264` 只排请求）。
- 复现路径：App 前台停在倒计时页，等待某步 `scheduledStart` → 无横幅提示（未实现 `willPresent` 默认被抑制）。
- 修复：设置 delegate 并实现 `userNotificationCenter(_:willPresent:) -> .banner/.sound`（可加 `banner`/`list`），顺带支持点按深链。

### P1-4 · “2 次免费后付费墙”可被轻易绕过（变现 + 元数据诚信）
- 位置：`EntitlementPolicy.canStartNewBake`（`EntitlementPolicy.swift:13,20-23`）只比对 `completedBakesCount`；而计数**仅在整段完成时 +1**（`BakeStore.swift:161-163`，`Models.swift:181-183`）；`startBake` 覆盖当前会话且不计数（`:135-148`），`cancelActiveBake` 也不计数（`:168-172`）。
- 复现路径：免费用户跑完 11 步后点 “Cancel Active Bake”（或直接重开）→ 计数不增 → 无限白嫖，付费墙永不出现。README `:10`/LAUNCH_KIT `:38,87` 的“2 次免费即付费墙”在行为层不成立。
- 修复：在**创建会话**时计数（或达到关键步即计数），并禁止/确认覆盖活动会话。

### P1-5 · 生产环境泄漏开发者调试文案
- 位置：`StoreKitManager.swift:60`（`"StoreKit unavailable in offline preview: …"`）、`:68,80`（`"Configure LoafClock.storekit in Xcode Scheme to test purchases."`）；直接渲染于 `LoafClockViews.swift:698-700`（付费墙）与 `:606-610`（设置）。
- 复现路径：断网启动→打开付费墙→点 Subscribe（`annualProduct==nil`）→ 用户看到 Xcode 配置指引。
- 修复：替换为用户向文案（如“暂时无法连接商店，请检查网络后重试”）+ 重试入口。

### P1-6 · “7 天免费试用”仅存在于本地沙盒配置，未在 ASC 落地；价格硬编码兜底
- 位置：试用仅配置在 `AppHost/LoafClock.storekit:47-51`（`P1W`/`free`），须手工在 ASC 重建（`docs/LAUNCH_KIT.md:85`）；价格兜底 `StoreKitManager.swift:13-14`（`"$19.99"/"$29.99"`）在商品加载失败时仍展示 → 与 App Store 实际本地化价不符，触碰 3.1.2 价格准确性。
- 修复：在 ASC 配置 Intro Offer；价格一律取 `Product.displayPrice`，加载失败则隐藏 CTA。

---

## [P2 建议]

- **室温/冷发酵算法可解释边界**：`Fe…estimatedBulkMinutes`（`FermentationEngine.swift:7-18`）把温度钳在 16–30°C、结果钳 120–540 min；UI 滑杆同为 16–30（`LoafClockViews.swift:155`），内部自洽，但**-16°C 以下冬季/30°C 以上夏季厨房无法表达真实曲线**，`remainingBulk = max(60, bulkTotal - foldPhaseTotal)`（`:42`）在折叠总时长 > 一发时长时会虚增；且忽略含水率差异（GF 95% 与 72% 仅靠 `styleFactor` 近似）。wiki `:45` 已自认未校准。建议对越界输入显式提示“曲线超出验证范围”。
- `+` 计数细节：`completeCurrentStep` 最后一步不计 `totalShiftMinutes`（`FermentationEngine.swift:141-148`）；`targetBakeReady` 在顺延/Done Now 后不再回算，与 `estimatedReadyTime`（`Models.swift:185-187`）漂移（仅显示层）。
- 持久化无 schema 版本：`BakeStore.load()` 静默吞掉解码失败（`BakeStore.swift:235-246`）→ 任何模型变更看起来像“数据丢失”。加 `schemaVersion` 与备份回退。
- 照片无回收：`PhotoStorage.swift:16-35` 写入 `Documents/LoafClockPhotos` 后从不清理；未设 `isExcludedFromBackup`（自行决定是否随 iCloud 备份）。
- 打包/权限核对：无 `PrivacyInfo.xcprivacy`、无 entitlements、pbxproj 无 `DEVELOPMENT_TEAM`/`SystemCapabilities`（`project.pbxproj` grep 无命中，需按 LAUNCH_KIT `:83` 手工填 Team/包名并启用 Live Activities 能力）；`NSSupportsLiveActivitiesFrequentUpdates=true`（`AppHost/Info.plist:27-28`）但并未 push 更新，属未证实声明，建议移除或真正接入。
- 测试未接入 Scheme：`LoafClock.xcodeproj/xcshareddata/xcschemes/LoafClock.xcscheme:30-31` `<Testables>` 为空，测试只能 `swift test`，Cmd-U 不跑。
- 启动不重建灵动岛：`BakeStore.init` 只 `load()`+`refreshNotificationAuth()`（`:48-58`），未调用 `sync…`，冷启后 LA/步进同步要等一次用户操作。
- 本地化：仅 `en`（pbxproj `knownRegions=en,Base`），而 ASO 规划了西语/英式槽位（LAUNCH_KIT `:21-24`）——元数据策略可行，但二进制与截图仍全英文。
- **卖点/能力偏差（转化隐患）**：灵动岛卡片**无任何可交互按钮**（`LoafBakeLiveActivityView.swift:41-77`），`+15m` 只能回到 App 内点，故 LAUNCH_KIT `:12,34,71`“Tap +15m … live on your Dynamic Island”属过度承诺；“Real 14-Day Starter Coach … side-by-side rise & jar photos”（`:36`）仅在 `starterLogs.count>=2` 且有照片时出现，且“Previous vs Latest”只比最近两条（`LoafClockViews.swift:440-448`），并非 14 天曲线。建议改文案或补 LA 交互（iOS 17+ 可做 `Button(intent:)`）。

---

## 结论：No-Go（阻断项修复前不可提交）

- 硬阻断：`P0-1`（3.1.2 缺条款/隐私链接，近乎必然拒审）、`P0-2`（倒推落过去、通知与灵动岛静默失效）。
- 变现阻断：`P1-4` 使“2 次免费→付费墙”形同虚设，付费转化不成立。
- 建议最小放行路径：先修 `P0-1 + P0-2 + P1-4`，再修 `P1-1/2/3/5`，随后按 LAUNCH_KIT 手工完成 ASC 商品/试用/隐私政策（`P1-6`）与签名能力配置；完成后再跑一次 `swift test` 与真机灵动岛验收。全部落地后可升为 **Conditional-Go**。

需要的话，我可以直接按上述 P0/P1 给出补丁（付费墙条款链接、`minimumLeadMinutes` 校验、计数改到会话创建、delegate 前台横幅、灵动岛 `Activity.update`），并补对应用例。