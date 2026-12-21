#!/usr/bin/env python3
"""Render 5 sets x 3 slides (1080x1920) TikTok/Reels/Reddit zero-cost validation carousels + landing page preview."""
import os
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "validation" / "site" / "assets"
OUT = ROOT / "validation" / "carousels"
OUT_IG = ROOT / "validation" / "carousels_ig_4x5"
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"

CAROUSELS = [
    {
        "id": "set1_late_fold",
        "theme": "Late Stretch & Fold / Rigid Timers",
        "slides": [
            {
                "type": "hook",
                "kicker": "EVERY WEEKEND SOURDOUGH BAKER",
                "quote": "“I was 25 minutes late for stretch & fold #3 and my sourdough app broke the entire schedule.”",
                "sub": "Resetting 6 separate kitchen timers with flour-covered hands shouldn't be normal.",
                "badge": "Swipe for the fix →",
                "bg": "#1F1611",
                "fg": "#FBF8F3",
            },
            {
                "type": "phone",
                "kicker": "THE 1-TAP FIX",
                "title": "Tap +15m Later once — every remaining step shifts together.",
                "img": "02_timeline.png",
                "caption": "Even if you're 30 min overdue, it resets cleanly from right now.",
            },
            {
                "type": "result",
                "kicker": "LIVE ON YOUR DYNAMIC ISLAND",
                "title": "Zero missed folds. Zero burnt loaves.",
                "img": "06_dynamic_island_home.png",
                "bullets": [
                    "Backward schedule from target bread-ready time",
                    "Dedicated final oven-ready alert",
                    "100% offline · No $40/yr fake AI subscription",
                ],
                "cta": "Comment “BETA” for free iPhone TestFlight access",
            },
        ],
    },
    {
        "id": "set2_fake_ai",
        "theme": "Tired of $40/yr Fake AI Starter Scanners",
        "slides": [
            {
                "type": "hook",
                "kicker": "REAL 1-STAR APP STORE REVIEW PAIN",
                "quote": "“Paid $40/year for an AI sourdough scanner that told me my flat, hungry starter was ‘92% peak’.”",
                "sub": "Blurry jar photos don't need cloud AI. They need honest visual tracking.",
                "badge": "What we built instead →",
                "bg": "#241712",
                "fg": "#FBF8F3",
            },
            {
                "type": "phone",
                "kicker": "ZERO FAKE AI SCORES",
                "title": "Real 14-Day Starter Coach + side-by-side rise comparison.",
                "img": "03_starter.png",
                "caption": "Includes honest troubleshoot cards for hooch, acetone smell & Day 4 slump.",
            },
            {
                "type": "result",
                "kicker": "FREE FOREVER",
                "title": "Starter Coach stays 100% free. No account required.",
                "img": "03_starter.png",
                "bullets": [
                    "Day 1–14 feeding ratios & expected look",
                    "Previous vs Latest rise & jar photos on-device",
                    "Zero servers · Zero fake AI paywalls",
                ],
                "cta": "Want the free iPhone beta? Comment “STARTER”",
            },
        ],
    },
    {
        "id": "set3_grams_and_temp",
        "theme": "Room Temp Backward Math + Grams/Cups",
        "slides": [
            {
                "type": "hook",
                "kicker": "WHY IS THIS STILL SO HARD?",
                "quote": "“Why do sourdough apps make me convert cups to grams on a sticky note and guess bulk ferment in winter?”",
                "sub": "A 66°F kitchen ferments almost 2x slower than a 78°F kitchen.",
                "badge": "See the backward planner →",
                "bg": "#1B1A17",
                "fg": "#FBF8F3",
            },
            {
                "type": "phone",
                "kicker": "SET READY TIME + ROOM TEMP",
                "title": "Pick when you want fresh bread. It works backwards.",
                "img": "01_plan.png",
                "caption": "1-tap g ↔ US cups & °F ↔ °C + custom hydration & cold proof.",
            },
            {
                "type": "result",
                "kicker": "REALISTIC SCHEDULES ONLY",
                "title": "Know the earliest achievable bake time before you mix.",
                "img": "02_timeline.png",
                "bullets": [
                    "Temperature-adjusted bulk fermentation curve",
                    "Automatic Today / Tomorrow cross-day timeline",
                    "1-tap +15m shift if your kitchen cools down",
                ],
                "cta": "Comment “BAKE” if you'd test this on your weekend loaf",
            },
        ],
    },
    {
        "id": "set4_gluten_free",
        "theme": "Gluten-Free Sourdough Mode",
        "slides": [
            {
                "type": "hook",
                "kicker": "GLUTEN-FREE BAKERS GET IGNORED",
                "quote": "“Every sourdough app tells me to do 4 stretch & folds — which completely tears gluten-free dough.”",
                "sub": "GF sourdough has different hydration, no gluten network, and needs a dedicated GF starter.",
                "badge": "Built-in from Day 1 →",
                "bg": "#231914",
                "fg": "#FBF8F3",
            },
            {
                "type": "phone",
                "kicker": "DEDICATED GLUTEN-FREE MODE",
                "title": "Single gentle fold, 95% hydration & real crumb replay.",
                "img": "04_crumb_log.png",
                "caption": "Log your room temp, real bulk duration & crumb notes to repeat wins.",
            },
            {
                "type": "result",
                "kicker": "REPEAT YOUR BEST LOAF",
                "title": "1-tap ‘Bake Again’ loads your exact winning settings.",
                "img": "01_plan.png",
                "bullets": [
                    "Dedicated Gluten-Free flour & starter labels",
                    "Single gentle fold schedule (no tearing)",
                    "100% offline on iPhone · Grams & Cups",
                ],
                "cta": "GF sourdough baker? Comment “GF” for early TestFlight",
            },
        ],
    },
    {
        "id": "set5_honest_pricing",
        "theme": "No Subscription Traps / Own Your Recipes",
        "slides": [
            {
                "type": "hook",
                "kicker": "SUBSCRIPTION FATIGUE IS REAL",
                "quote": "“I forgot to cancel a 3-day trial, got billed $40, and lost access to my own bread logs when I quit.”",
                "sub": "A kitchen timer should never hold your bake history hostage.",
                "badge": "How LoafClock does it →",
                "bg": "#1D1614",
                "fg": "#FBF8F3",
            },
            {
                "type": "phone",
                "kicker": "YOUR DATA STAYS YOURS",
                "title": "2 full bakes free. JSON backup free forever.",
                "img": "04_crumb_log.png",
                "caption": "All logs & photos stay on your iPhone — zero cloud lock-in.",
            },
            {
                "type": "result",
                "kicker": "ONE-TIME OPTION INCLUDED",
                "title": "$19.99/year OR pay $29.99 once forever.",
                "img": "06_dynamic_island_home.png",
                "bullets": [
                    "2 full dynamic bakes free before paying a cent",
                    "14-Day Starter Coach & JSON export free forever",
                    "Pay once ($29.99) if you hate subscriptions",
                ],
                "cta": "Would you pay $29.99 once for this? Drop a comment ↓",
            },
        ],
    },
]


def slide_html(slide, height=1920):
    t = slide["type"]
    compact = height <= 1400
    icon_uri = (ASSETS / "icon.png").as_uri()
    if t == "hook":
        pad = "84px 86px 92px" if compact else "130px 92px 140px"
        q_size = "64px" if compact else "76px"
        q_mb = "36px" if compact else "54px"
        sub_size = "35px" if compact else "40px"
        k_mb = "28px" if compact else "44px"
        pill_pad = "22px 42px" if compact else "26px 46px"
        return f"""<!DOCTYPE html><html><head><meta charset="utf-8">
<meta name="viewport" content="width=1080, initial-scale=1.0">
<style>
  * {{ box-sizing: border-box; margin: 0; padding: 0; }}
  body {{
    width: 1080px; height: {height}px; overflow: hidden;
    background: {slide['bg']}; color: {slide['fg']};
    font-family: -apple-system, BlinkMacSystemFont, "SF Pro Display", sans-serif;
    display: flex; flex-direction: column; justify-content: space-between;
    padding: {pad};
  }}
  .top {{ display: flex; align-items: center; gap: 22px; }}
  .top img {{ width: 68px; height: 68px; border-radius: 17px; }}
  .brand {{ font-size: 32px; font-weight: 700; letter-spacing: -0.01em; color: #F2DFC8; }}
  .kicker {{
    font-size: 26px; font-weight: 800; letter-spacing: 0.12em;
    color: #EE8A45; margin-bottom: {k_mb};
  }}
  .quote {{
    font-size: {q_size}; font-weight: 800; line-height: 1.16; letter-spacing: -0.025em;
    margin-bottom: {q_mb};
  }}
  .sub {{
    font-size: {sub_size}; line-height: 1.42; color: #D4C5B9; font-weight: 500;
  }}
  .pill {{
    align-self: flex-start; background: #D96B27; color: #FFF;
    font-size: 32px; font-weight: 700; padding: {pill_pad}; border-radius: 999px;
  }}
</style></head><body>
  <div class="top"><img src="{icon_uri}" /><span class="brand">LoafClock · iOS</span></div>
  <div>
    <div class="kicker">{slide['kicker']}</div>
    <div class="quote">{slide['quote']}</div>
    <div class="sub">{slide['sub']}</div>
  </div>
  <div class="pill">{slide['badge']}</div>
</body></html>"""

    img_uri = (ASSETS / slide["img"]).as_uri()
    if t == "phone":
        pad = "62px 76px 60px" if compact else "110px 80px 100px"
        h1_size = "48px" if compact else "62px"
        frame_w = "378px" if compact else "555px"
        frame_rad = "46px" if compact else "68px"
        frame_bw = "10px" if compact else "14px"
        cap_size = "30px" if compact else "34px"
        return f"""<!DOCTYPE html><html><head><meta charset="utf-8">
<meta name="viewport" content="width=1080, initial-scale=1.0">
<style>
  * {{ box-sizing: border-box; margin: 0; padding: 0; }}
  body {{
    width: 1080px; height: {height}px; overflow: hidden;
    background: #FBF8F3; color: #221710;
    font-family: -apple-system, BlinkMacSystemFont, "SF Pro Display", sans-serif;
    display: flex; flex-direction: column; align-items: center; justify-content: space-between;
    padding: {pad}; text-align: center;
  }}
  .kicker {{
    font-size: 24px; font-weight: 800; letter-spacing: 0.12em; color: #D96B27; margin-bottom: 14px;
  }}
  h1 {{
    font-size: {h1_size}; font-weight: 800; line-height: 1.14; letter-spacing: -0.025em;
    max-width: 920px;
  }}
  .frame {{
    width: {frame_w}; border-radius: {frame_rad}; overflow: hidden;
    border: {frame_bw} solid #1C1613; background: #000;
    box-shadow: 0 28px 60px rgba(34,23,16,0.20);
  }}
  .frame img {{ width: 100%; display: block; }}
  .cap {{
    font-size: {cap_size}; color: #6B5C52; font-weight: 600; max-width: 880px; line-height: 1.35;
  }}
</style></head><body>
  <div>
    <div class="kicker">{slide['kicker']}</div>
    <h1>{slide['title']}</h1>
  </div>
  <div class="frame"><img src="{img_uri}" /></div>
  <div class="cap">{slide['caption']}</div>
</body></html>"""

    bullets_html = "".join(f"<li>{b}</li>" for b in slide["bullets"])
    pad = "64px 80px 66px" if compact else "100px 84px 110px"
    h1_size = "48px" if compact else "60px"
    h1_mb = "16px" if compact else "36px"
    frame_w = "318px" if compact else "390px"
    frame_rad = "42px" if compact else "52px"
    frame_bw = "9px" if compact else "11px"
    li_size = "31px" if compact else "34px"
    li_gap = "24px" if compact else "30px"
    cta_pad = "28px 36px" if compact else "40px 44px"
    cta_text = "32px" if compact else "36px"
    cta_img = "72px" if compact else "84px"
    return f"""<!DOCTYPE html><html><head><meta charset="utf-8">
<meta name="viewport" content="width=1080, initial-scale=1.0">
<style>
  * {{ box-sizing: border-box; margin: 0; padding: 0; }}
  body {{
    width: 1080px; height: {height}px; overflow: hidden;
    background: #FBF8F3; color: #221710;
    font-family: -apple-system, BlinkMacSystemFont, "SF Pro Display", sans-serif;
    display: flex; flex-direction: column; justify-content: space-between;
    padding: {pad};
  }}
  .kicker {{
    font-size: 24px; font-weight: 800; letter-spacing: 0.12em; color: #D96B27; margin-bottom: 14px;
  }}
  h1 {{
    font-size: {h1_size}; font-weight: 800; line-height: 1.14; letter-spacing: -0.025em; margin-bottom: {h1_mb};
  }}
  .mid {{
    display: flex; align-items: center; gap: 44px;
  }}
  .frame {{
    width: {frame_w}; flex-shrink: 0; border-radius: {frame_rad}; overflow: hidden;
    border: {frame_bw} solid #1C1613; background: #000;
    box-shadow: 0 24px 52px rgba(34,23,16,0.20);
  }}
  .frame img {{ width: 100%; display: block; }}
  ul {{ list-style: none; display: flex; flex-direction: column; gap: {li_gap}; }}
  li {{
    font-size: {li_size}; font-weight: 600; line-height: 1.32; color: #2F2119;
    padding-left: 40px; position: relative;
  }}
  li::before {{
    content: "✓"; position: absolute; left: 0; top: 0; color: #D96B27; font-weight: 900;
  }}
  .cta {{
    background: #221710; color: #FBF8F3; border-radius: 28px;
    padding: {cta_pad}; display: flex; align-items: center; gap: 24px;
  }}
  .cta img {{ width: {cta_img}; height: {cta_img}; border-radius: 18px; flex-shrink: 0; }}
  .cta-text {{ font-size: {cta_text}; font-weight: 700; line-height: 1.28; }}
</style></head><body>
  <div>
    <div class="kicker">{slide['kicker']}</div>
    <h1>{slide['title']}</h1>
  </div>
  <div class="mid">
    <div class="frame"><img src="{img_uri}" /></div>
    <ul>{bullets_html}</ul>
  </div>
  <div class="cta">
    <img src="{icon_uri}" />
    <div class="cta-text">{slide['cta']}</div>
  </div>
</body></html>"""


def render_html(html_path: Path, png_path: Path, width: int, height: int):
    cmd = [
        CHROME,
        "--headless=new",
        "--disable-gpu",
        "--hide-scrollbars",
        f"--window-size={width},{height}",
        "--force-device-scale-factor=1",
        f"--screenshot={png_path}",
        html_path.as_uri(),
    ]
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def render_pack(out_dir: Path, height: int, tmp_dir: Path):
    out_dir.mkdir(parents=True, exist_ok=True)
    for c in CAROUSELS:
        set_dir = out_dir / c["id"]
        set_dir.mkdir(parents=True, exist_ok=True)
        for idx, slide in enumerate(c["slides"], start=1):
            html_file = tmp_dir / f"{c['id']}_{height}_{idx}.html"
            html_file.write_text(slide_html(slide, height=height), encoding="utf-8")
            png_file = set_dir / f"slide_{idx}.png"
            render_html(html_file, png_file, 1080, height)
            print(f"Rendered {png_file.relative_to(ROOT)}")


def main():
    ig_only = "--ig-only" in sys.argv
    with tempfile.TemporaryDirectory() as tmp:
        tmp_dir = Path(tmp)
        if not ig_only:
            render_pack(OUT, 1920, tmp_dir)
        render_pack(OUT_IG, 1350, tmp_dir)

    if not ig_only:
        site_preview = ROOT / "validation" / "site_preview_desktop.png"
        render_html(ROOT / "validation" / "site" / "index.html", site_preview, 1280, 1800)
        print(f"Rendered {site_preview.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
