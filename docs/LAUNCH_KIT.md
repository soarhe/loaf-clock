# LoafClock Zero-Cost Launch Kit（ASO + TestFlight + Short-Form Scripts）

> 定位：面向美区家庭酸面包烘焙者的 **\$0 投放成本** 上线素材包。所有文案均直接回应 `Loaflo`（近期 4 国均分 2.65★）与 `Rise: Baking` 差评中的高频痛点。

---

## 1. App Store Connect 元数据（US 主区）

- **App Name（≤30 chars）**：`LoafClock: Sourdough Timer`（26 chars）
- **Subtitle（≤30 chars）**：`Live Island & Bulk Ferment Log`（30 chars）
- **Promotional Text（170 chars）**：
  `Missed a stretch & fold? Open LoafClock, tap +15m with floury hands, and your whole schedule + Dynamic Island countdown shifts together. Grams, cups & Gluten-Free.`
- **Primary Category**：`Food & Drink` / **Secondary Category**：`Utilities`
- **Privacy Nutrition Label**：`Data Not Collected`（100% 本地存储，无云端账号、无第三方追踪）

### 100 字符关键词槽（US + 免费跨区叠加）
> Apple 美区 App Store 会同步索引 `English (U.S.)` 与 `Spanish (Mexico)` 等共 10 个语言区槽位，以下先配置高转化主槽与副槽（均不含空格、不重复 App Name/Subtitle 中已出现的 `loafclock, sourdough, timer, live, island, bulk, ferment, log`）：

- **English (U.S.)（97 chars）**：
  `starter,bread,baking,schedule,calculator,hydration,recipe,crumb,gluten,free,grams,proof,levain`
- **Spanish (Mexico)（94 chars，面向美区英语长尾补漏）**：
  `baker,dough,dutch,oven,stretch,fold,tracker,journal,ratio,feed,wild,yeast,artisan,boule,metric`
- **English (UK / CA / AU) 差异词**：
  `banneton,autolyse,levain,scoring,country,loaf,flour,water,salt,scale,temperature,room,fridge`

---

## 2. App Store 前 5 张首图文案（直击竞品差评）

可直接基于 `qa_screenshots/` 的真实 iPhone 17 Pro 截图套入简洁纯色框（禁止廉价渐变）：

| 序号 | 大标题（4–6 词） | 副标题（直击差评） | 对应界面截图 |
|---|---|---|---|
| **1** | **Hands Covered in Flour?** | **Big +15m auto-shift button synced live to Dynamic Island** | `06_dynamic_island_home.png` + `02_timeline.png` |
| **2** | **Bake to Your Room Temp** | **Backward schedule from ready time · Grams & US Cups** | `01_plan.png` |
| **3** | **Real 14-Day Starter Coach** | **Log rise + jar photos side-by-side — zero fake AI scores** | `03_starter.png` |
| **4** | **Built-in Gluten-Free Mode** | **Dedicated GF starter guide + gentle single-fold timing** | `01_plan.png`（切换 Gluten-Free） |
| **5** | **Your Loaves. Your Device.** | **2 free bakes · \$19.99/yr or \$29.99 once · Free JSON logs** | `04_crumb_log.png` + `05_paywall.png` |

---

## 3. `r/Sourdough` 零成本 TestFlight 种子用户招募帖

> 发帖前先检查社区当日自荐规则（如周日/置顶帖规则），全程保持独立开发者诚恳语气，收集 15–20 名真实烘焙者反馈并持续补进痛点清单。

**Title**：
`I got tired of resetting 6 kitchen timers when my bulk ferment ran late, so I built an offline iOS sourdough timer with Dynamic Island auto-shift (free TestFlight)`

**Body**：
> Hey r/Sourdough — I'm an indie iOS dev who bakes on weekends and kept running into two annoyances with existing sourdough apps:
>
> 1. If a stretch & fold ran 20 minutes late (kids, errands, colder kitchen), the whole schedule broke and I had to redo the math manually.
> 2. A lot of newer apps charge \$40/year for "AI starter photo scanning" that gives random scores, and don't even support grams or gluten-free schedules properly.
>
> So I built **LoafClock** — 100% offline on iPhone, no account, no fake AI scoring:
> - **Backward schedule by kitchen temp**: Pick when you want fresh bread + your room temp (°F/°C) → generates feed, mix, folds, bulk, cold proof, and Dutch oven bake steps.
> - **Dynamic Island + wet-hand `+15m` / `Done Now`**: Tap once and every remaining step + notification shifts together.
> - **Metric grams & US cups** + built-in **Gluten-Free** single-fold schedule.
> - **Free forever 14-day starter tracker** (side-by-side jar photo compare) and **1-tap JSON backup**.
>
> Looking for ~20 home bakers to test it on a real weekend bake via TestFlight and tell me what's annoying or inaccurate in the bulk fermentation curve. Comment or DM if you'd like the TestFlight link (completely free during beta; happy to give early testers lifetime access).

---

## 4. `#sourdoughtok` / Reels 短视频模板（1 套 15s 主体 + 3 组 3s 开头）

> 遵循 Victor Guo「1 条 15 秒实拍产品主体 + 拆拍多个 3 秒痛点钩子」打法，先发 5 条零成本自测，**只看评论区有没有人主动问 App 名字**。

### 15 秒通用产品实拍主体（手机俯拍厨房台面 + iPhone 17 Pro 实机）
- **03–07s**：镜头给到满手面粉，iPhone 锁屏/灵动岛亮着 `🔥 00:00 Stretch & Fold 2/4`。
- **07–11s**：用干净小指轻点大按钮 `+15m Later` → 屏幕里后续 8 个发酵与烘烤时间整串顺延 15 分钟，灵动岛同步刷新倒计时。
- **11–15s**：切开刚出炉的乡村酸面包（脆壳/气孔），字幕：`LoafClock · Grams, Cups & Gluten-Free · No \$40/yr fake AI`。

### 3 组 3 秒高转化开头（Hook）
1. **痛点共鸣钩子**：*"POV: you're 30 minutes late for your 3rd stretch and fold and your sourdough app just broke the entire schedule."*
2. **竞品反差钩子**：*"I stopped paying \$40/year for an app that tells me my dead sourdough starter is '92% peak' from a blurry photo."*
3. **极客效率钩子**：*"The only iPhone Dynamic Island timer actually built for flour-covered hands."*

---

## 5. App Store Connect 上架前 6 步硬性检查清单

1. **签名与包名**：在 Xcode 打开 `LoafClock.xcodeproj`，分别给 `LoafClock` 和 `LoafClockWidget` 选中你的 Apple Developer Team，并将 Bundle ID 改为专属域名（如 `com.<yourname>.loafclock` 与 `com.<yourname>.loafclock.widget`）。
2. **核验 Privacy Policy 页面**：代码已指向 `https://soarhe.github.io/loaf-clock/privacy.html`（由 `.github/workflows/pages.yml` 自动部署 `validation/site/`），上线前确认邮箱联系方式已替换为你的常用支持邮箱，并在 App Store Connect 填写同一 URL（EULA 直接沿用 Apple 标准 EULA）。
3. **创建 2 个 IAP 商品并配置 Intro Offer**：
   - 自动续费年订：`com.loafclock.pro.annual`（\$19.99/yr，**必须在 ASC 后台实际配置 7-day Free Trial Introductory Offer**；未配置时 App 会自动隐藏试用文案、仅显示标准价格）。
   - 非消耗型买断：`com.loafclock.pro.lifetime`（\$29.99 一次性买断）。
4. **区分本地 `.storekit` 与真实 ASC Sandbox 验收**：
   - 本地 Xcode `Cmd + R`（挂载 `AppHost/LoafClock.storekit`）仅做 UI/流程自测；
   - **提审前必须**用真机 + App Store Connect Sandbox 测试账号完整跑通：年订试用、买断、断网重启保留 Pro、Restore Purchases 与取消续订。
5. **补齐截图尺寸与真机长时间验证**：当前支持 iPhone + iPad，提审前按 ASC 当前要求补齐对应尺寸截图，并真机实测跨 8 小时冷藏后的本地通知与出炉最终提醒。
6. **申请 Apple Small Business Program**（抽成 30% → **15%**）→ 先发 TestFlight 给 15–20 名 `r/Sourdough` 真实烘焙者校准发酵曲线后再正式提审。
