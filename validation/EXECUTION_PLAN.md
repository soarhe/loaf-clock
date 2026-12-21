# LoafClock 7 天零成本外部验证执行手册（\$0 花费，不提前交 \$99 开发者年费）

> 目标：在交 \$99 Apple Developer 年费之前，用 **5 组 3 页图文轮播 + 1 个静态预约落地页 + 1 篇社区发帖**，验证**陌生真实烘焙者是否会主动追问下载/留下邮箱**。
> 铁律（来自原文 Scratch AI 验证法）：**不看播放量，只看自然评论区追问“叫什么 App / 在哪下”以及真实预约邮箱数。**

---

## 一、3 分钟免费上线静态落地页与隐私政策页（\$0）

落地页目录：[`validation/site/`](site/)（含 `index.html`、`privacy.html`、`assets/`）。

1. **接入免费邮箱收集（1 分钟，0 后端）**：
   - 打开 `https://formspree.io` 注册免费账号 → 新建表单拿到形如 `https://formspree.io/f/xxxxxx` 的地址；
   - 把 `validation/site/index.html` 中 `<form ... action=""` 改成 `action="https://formspree.io/f/xxxxxx"` 即可自动收邮件。
2. **免费托管上线（2 分钟，任选其一）**：
   - **Netlify Drop（最快，无需 Git）**：打开 `https://app.netlify.com/drop`，把整个 `validation/site/` 文件夹拖进去，立刻得到一个免费 `https://xxx.netlify.app` 链接（同时 `https://xxx.netlify.app/privacy.html` 后续直接可用作 App Store 隐私政策链接）。
   - **GitHub Pages / Cloudflare Pages**：直接推送 `validation/site/` 到公开仓库并开启 Pages。

---

## 二、5 组图文轮播发布排期与配文（直接发 TikTok / Instagram Reels / 小红书海外号）

素材路径：`validation/carousels/`（每组 `slide_1.png` + `slide_2.png` + `slide_3.png`，1080×1920 竖屏无裁切）。

| 天数 | 素材目录 | 配文（Caption） | 标签（Hashtags） |
|---|---|---|---|
| **Day 1** | `set1_late_fold/` | `Running 25 mins late for stretch & fold #3 used to wreck my entire weekend bake. So I built a 1-tap +15m auto-shift timer synced to iPhone Dynamic Island. Free TestFlight beta soon — comment BETA if you want in.` | `#sourdough #sourdoughtok #sourdoughbread #homebaker #bakingtips` |
| **Day 2** | `set2_fake_ai/` | `Why are sourdough apps charging $40/year to guess your starter peak from a blurry jar photo? Built a 100% offline 14-day starter coach + side-by-side rise log that stays free forever. Comment STARTER for the beta.` | `#sourdoughstarter #sourdoughforbeginners #sourdoughtok #wildyeast` |
| **Day 3** | `set3_grams_and_temp/` | `My kitchen is 66°F in winter and 78°F in summer — fixed schedules never work. Pick when you want fresh bread + your room temp and it builds the whole timeline backwards (grams & US cups). Comment BAKE to test.` | `#sourdoughbaking #artisanbread #sourdoughtok #breadmaking` |
| **Day 4** | `set4_gluten_free/` | `Every sourdough app tells you to do 4 stretch & folds — which ruins gluten-free dough. Added a built-in Gluten-Free mode with 1 gentle fold, custom hydration & crumb log replay. Comment GF if you bake GF sourdough!` | `#glutenfreesourdough #glutenfreebaking #sourdough #celiacsafe` |
| **Day 5** | `set5_honest_pricing/` | `Hot take: a kitchen timer shouldn't trap you in a $40/yr subscription or lock your own bread logs. 2 free bakes, free JSON export forever, and a $29.99 pay-once option. Would you actually use this?` | `#sourdough #indieapp #sourdoughtok #homebaking` |

### 进阶加分项（Day 6–7，零成本实拍 1 条 15 秒视频）
- **无需 \$99 开发者账号**也能装到你自己 iPhone 上实拍：
  1. 在 Xcode 打开 `LoafClock.xcodeproj` → 登录你的普通免费 Apple ID（Personal Team）→ 用数据线连上你的 iPhone；
  2. 把 Bundle ID 临时改为 `com.<yourname>.loafclock.dev` 与 `com.<yourname>.loafclock.dev.widget`，按 `Cmd + R` 安装到真机（免费个人签名有效期 7 天）；
  3. 俯拍厨房台面：满手沾一点干面粉 → 手机锁屏亮出灵动岛倒计时 → 点进 App 点 `+15m Later` → 整个时间线瞬间顺延，15 秒一镜到底。

---

## 三、第 7 天硬性 Go / No-Go 裁决门槛

| 指标（7 天累计，仅统计陌生人自然互动） | 判定 | 下一步动作 |
|---|---|---|
| **自然评论/私信追问 ≥ 15 条** 或 **落地页预约邮箱 ≥ 30 个** | **GO（验证通过）** | 立刻开通 \$99 Apple Developer 账号 → 替换 `privacyPolicyURL` 为上线地址 → 跑一轮 R2 复审 → 发 TestFlight 给这批预约者并上线美区。 |
| **自然追问 5–14 条** 或 **预约邮箱 10–29 个** | **ITERATE（换钩子再测 3 天）** | 看哪一组互动最高（如 Gluten-Free 或 Fake AI 痛点），围绕该单一痛点补拍 3 条实拍短视频再判一次。 |
| **发完 5 组自然追问 < 5 条** 且 **预约邮箱 < 10 个** | **NO-GO（零沉没成本止损）** | **不买 \$99 账号、不再继续堆功能**，直接切入双商店备选池 #2（`soap making calculator` 皂基配方计算器，双端 0 巨头且竞品断更 218 天，\$39.99/年）。 |
