<p align="center">
  <img src="docs/assets/icon.png" width="128" alt="JuiceFlow icon">
</p>

<h1 align="center">JuiceFlow 简体中文版</h1>

<p align="center">
  基于 <a href="https://github.com/imadhy/juice-flow">imadhy/juice-flow</a> 的简体中文 Fork。
</p>

<p align="center"><b>改动摘要</b>：全中文界面 · macOS 菜单栏中文 · 菜单栏始终显示实时功耗（W）</p>

---

<h1 align="center">JuiceFlow</h1>

<p align="center">
  <b>The macOS energy monitor that speaks in minutes of battery life — not percentages.</b>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14%2B-blue" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Swift-6-orange" alt="Swift 6">
  <img src="https://img.shields.io/badge/Apple%20Silicon-native-black" alt="Apple Silicon">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT"></a>
  <a href="https://github.com/imadhy/juice-flow/actions/workflows/ci.yml"><img src="https://github.com/imadhy/juice-flow/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
</p>

<p align="center">
  <img src="docs/assets/dashboard.png" width="850" alt="JuiceFlow dashboard">
</p>

Activity Monitor tells you an app has an *energy impact of 47*. JuiceFlow tells you what that actually means: **quit it and get 38 more minutes of battery.**

> 🇨🇳 本 Fork 已提供**简体中文界面**。上游原版 UI 为法语，欢迎向官方仓库提交本地化 PR。

## 构建（简体中文版）

```sh
git clone https://github.com/2922178532/JuiceFlow-Chinese.git
cd JuiceFlow-Chinese
xcode-select --install   # 若尚未安装 Command Line Tools
./scripts/bundle.sh      # 生成 build/JuiceFlow.app
```

精确模式需配置 powermetrics sudo 权限（设置 → 测量 → 开启精确模式，或见下方 Precision mode 说明）。

## Features

- **Battery time as the hero metric** — the gauge shows *how long you have left*, computed from the real remaining energy (mAh × voltage) and a 2-minute rolling average of your actual drain. No jumpy estimates.
- **Live power flow** — watts flowing from charger → Mac → battery in real time, read from SMC sensors (the same source as iStat Menus). Watch the battery chip in when your charger can't keep up.
- **Real watts per app** — precision mode streams `powermetrics` (Apple's own measurement tool): P/E-core-aware energy, GPU, and the processes nothing else shows you (WindowServer, kernel). Helpers are grouped under their parent app, exactly like Activity Monitor does.
- **Autonomy cost** — the signature feature: select any app and see *“+1 h 03 by quitting this app — 2 h 30 → 3 h 33”*.
- **A discreet bodyguard** — 🔥 runaway and 🌙 background-heavy badges, and (on battery only) actionable notifications with a **Quit** button and the estimated minutes you'd win. Snooze and sensitivity settings included.
- **History** — battery curve over 24 h, energy consumed per app per day, day-over-day comparison. Plain SQLite, 30/90-day retention.
- **Menu bar companion** — your live drain in watts (the number macOS never shows you), top 5 hungry apps, one click from anywhere.
- **It practices what it preaches** — JuiceFlow measures itself in its own ranking: ~200 mW with the dashboard open, virtually invisible when closed (the measurement stream slows to one sample / 30 s).
- **Built-in updates** — a daily, quiet check against GitHub Releases; one click downloads the new version, swaps the bundle (old one goes to the Trash) and relaunches. No Sparkle, no daemon — ~200 lines you can audit in `UpdateService.swift`.

## Install

### Build from source (recommended — no Xcode needed)

All you need is [Command Line Tools](https://developer.apple.com/download/all/) (`xcode-select --install`):

```sh
git clone https://github.com/imadhy/juice-flow.git
cd juice-flow
./scripts/bundle.sh   # builds, signs (ad-hoc) and launches JuiceFlow.app
```

The bundle ends up in `build/JuiceFlow.app` — drag it to `/Applications` if you like it.

### Download the .dmg

Grab the latest release from [Releases](https://github.com/imadhy/juice-flow/releases). The app is **not notarized** (this is an unsigned open source project — no Apple Developer subscription): on first launch macOS will refuse to open it. Either:

- **System Settings → Privacy & Security → “Open Anyway”**, or
- clear the quarantine flag yourself: `xattr -cr /Applications/JuiceFlow.app`

That friction is a one-time thing: from there, the app updates itself (Settings → “Mises à jour”, or the sparkles row in the menu bar popover). Self-updates don't re-trigger Gatekeeper — files downloaded by the app itself carry no quarantine flag.

## Precision mode & security

JuiceFlow works out of the box with no privileges (per-app impact estimated from CPU deltas, Activity-Monitor style). For **real watts**, it needs `powermetrics`, which requires root. Instead of shipping an opaque root daemon, JuiceFlow installs **one auditable line**:

```
<your-user> ALL=(root) NOPASSWD: /usr/bin/powermetrics
```

- written to `/etc/sudoers.d/juiceflow-powermetrics` after **your explicit consent** (native admin prompt),
- validated with `visudo` (and deleted if invalid),
- scoped to a single read-only Apple diagnostics binary, for your user only,
- removable at any time from the app's Settings, or with `sudo rm /etc/sudoers.d/juiceflow-powermetrics`.

You can audit the whole mechanism in [`PowerMetricsService.swift`](Sources/JuiceFlow/PowerMetrics/PowerMetricsService.swift). A signed `SMAppService` daemon would be the canonical alternative, but it only makes sense for notarized distribution.

## How it works

| Data | Source | Privileges |
|---|---|---|
| Charge %, health, cycles, temperature | IOKit `AppleSmartBattery` registry | none |
| Live watts (battery / system / charger) | SMC keys `PPBR` / `PSTR` / `PDTR` | none |
| Per-app power (precision) | `powermetrics --samplers tasks` (mW, P/E-aware) | sudoers rule |
| Per-app impact (fallback) | `libproc` CPU deltas + responsible-PID grouping | none |
| Autonomy model | remaining Wh ÷ 2-min rolling drain average | none |
| History | SQLite (WAL) in `~/Library/Application Support/JuiceFlow/` | none |

Built with SwiftUI + Swift 6 strict concurrency, and compiled with **Swift Package Manager only** — the absence of Xcode shaped the whole architecture (hand-rolled app bundling, SQLite instead of SwiftData, the app icon is generated by code).

## CLI diagnostics

The binary doubles as a diagnostic tool:

```sh
.build/debug/JuiceFlow --dump            # battery + SMC + autonomy readings
.build/debug/JuiceFlow --top [s]         # estimation-mode ranking (cross-check with `top`)
.build/debug/JuiceFlow --pm [s]          # powermetrics parsing + JuiceFlow's own consumption
JuiceFlow.app/Contents/MacOS/JuiceFlow --check-update    # latest release vs installed
JuiceFlow.app/Contents/MacOS/JuiceFlow --install-update  # OTA update from the terminal
```

## Roadmap

- [ ] English / localized UI
- [ ] Homebrew tap
- [ ] Weekly digest (“your energy, wrapped”)
- [ ] Charge coach (80 % limit insights, undersized-charger detection)
- [ ] Signed builds + `SMAppService` daemon (needs sponsoring an Apple Developer membership)

## ⚡ Vibe coded

This project was built end-to-end through **vibe coding**: an iterative pair-programming session between a human — product vision, design taste, testing on real hardware, every decision — and an AI agent ([Claude Code](https://claude.com/claude-code)), from an empty folder to this release: the dashboard, the `powermetrics` integration, the autonomy model, the history, the notifications… and this very README. Every feature was reviewed, measured and accepted by a human before landing — the commit history tells the whole story, dead ends included.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Good first issues: UI localization, new daemon glyphs, threshold tuning.

## License

[MIT](LICENSE) © Imad El Hitti
