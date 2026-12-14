# AI Quota — KDE Plasma 6 Panel Widget

A native KDE Plasma 6 panel widget styled around **macOS Tahoe Liquid Glass** aesthetics (with automatic **Stock Plasma 6** fallback) for tracking AI agent quota usage, burn-rate pace, and reset schedules directly from your panel.

![AI Quota Widget Preview](screenshots/preview.png)

---

## Design Philosophy

- **Quiet & Glanceable:** Sits cleanly in a macOS-style menu bar or standard Plasma panel with translucent hover capsules, tabular `SF Pro Text` numerals, and adaptive wallpaper ink when running with Tahoe.
- **Universal Plasma 6 Support:** Automatically uses **macOS Tahoe Liquid Glass** (`org.kde.mac.tahoe.launcher`) when installed, and gracefully falls back to **native Plasma 6** (`PlasmaCore.Dialog` + `Kirigami.Theme`) on Breeze or any other Plasma theme.
- **Semantic Clarity Without Noise:** Monochrome or quiet during normal operation, shifting to macOS semantic accents (**amber** `#ff9f0a` below 25%, **red** `#ff3b30` below 10%) only when quota runs low.
- **Non-Blocking & Offline-Resilient:** Polls asynchronously in the background and caches snapshots (`~/.cache/plasma-ai-quota/state.json`) plus historical samples (`history.json`) for instant startup, sparklines, and burn-rate estimates.

---

## Features

- **5-Hour & Weekly Dual Menu Bar Display:** View both `5h` and `W` limits side by side (`5h 92% · W 69%`) with inline pill bars, circular progress ring, or dual group mini-bars.
- **5 Menu Bar Layouts:** `5-Hour & Weekly (Both)` *(default)*, `Icon + Percentage + Progress Bar`, `Icon + Percentage`, `Icon Only`, and `Dual Group Mini-Bars`.
- **4 Custom Vector AI Icons** (`12–24px` configurable):
  - **AI Sparkles (Liquid Gradient)** *(default)*
  - **AI Sparkles (Monochrome)**
  - **AI Neural Chip (Monochrome)**
  - **AI Liquid Orb (Gradient)**
- **Multi-Provider Architecture:**
  - **Antigravity (`agy`):** Live Gemini & Claude/GPT 5-hour and weekly buckets via `agy usage --json`.
  - **OpenRouter API:** Credit remaining tracking via `https://openrouter.ai/api/v1/key`.
  - **Custom Shell Provider:** Point any custom CLI or script (e.g. Claude Code, Codex, or local telemetry) outputting JSON to add your own quota bars.
- **History Sparklines & Burn-Rate Pace:** Tracks recent samples per bucket to render trend sparklines and estimate whether current usage is `On pace` or will deplete before reset (`~4h 15m at pace`).
- **Low-Quota Desktop Notifications:** Sends one-shot `notify-send` alerts when crossing warning or critical thresholds, automatically resetting once the quota window refreshes.
- **Configurable Spacing & Padding:** Independent **Padding before**, **Padding after**, and **Inner capsule padding** controls prevent overlap with neighboring panel widgets.

---

## Requirements

- **KDE Plasma 6.6+** (`kpackagetool6`, Qt 6, KF6) — tested on Fedora 45 KDE Plasma 6.8.4 (Wayland)
- **Python 3** (standard library only, zero external Python dependencies)
- **At least one enabled provider:**
  - [Antigravity CLI (`agy`)](https://antigravity.google) signed in (`agy usage --json`), **or**
  - An **OpenRouter API key**, **or**
  - A **Custom Shell Provider** script outputting JSON
- *(Optional)* [macos-tahoe-liquid-kde](https://github.com/lestercorderomurillo/macos-tahoe-liquid-kde) for Tahoe Liquid Glass popovers & adaptive wallpaper ink (falls back to native Plasma 6 styling automatically if absent)
- *(Optional)* `notify-send` (`libnotify`) for low-quota desktop alerts

---

## Installation

### Option A: Install from GitHub Releases (`.plasmoid`)

1. Download `ai-quota.plasmoid` from the [Releases](https://github.com/prashant-nagare/plasma-ai-quota-widget/releases) page.
2. Right-click your panel → **Enter Edit Mode** → **Add Widgets…** → **Get New Widgets…** → **Install Widget from Local File…** and select `ai-quota.plasmoid` (or run `kpackagetool6 -t Plasma/Applet -i ai-quota.plasmoid`).

### Option B: Clone and Install via Script

```bash
git clone https://github.com/prashant-nagare/plasma-ai-quota-widget.git
cd plasma-ai-quota-widget
./install.sh
```

### Add to Your Panel

1. Right-click your panel and click **Enter Edit Mode**.
2. Click **Add Widgets…** and search for **AI Quota**.
3. Drag **AI Quota** onto your panel.
4. Right-click the widget → **Configure AI Quota…** to customize layout, icon, providers, notifications, and padding.

### Upgrading, Packaging & Uninstalling

```bash
# Upgrade from source
git pull && ./install.sh && systemctl --user restart plasma-plasmashell

# Build a distributable .plasmoid archive
./install.sh --package ai-quota.plasmoid

# Preview standalone without adding to a panel
plasmawindowed com.reaperg0d.aiquota

# Uninstall
./install.sh --uninstall
```

---

## Multi-Provider Setup

Open **Configure AI Quota → Providers** to toggle and configure any combination of providers:

1. **Antigravity (`agy`):** Enabled by default (`agy usage --json`).
2. **OpenRouter API:** Enable and enter your API key (or export `OPENROUTER_API_KEY` in your user session environment).
3. **Custom Provider Command:** Enable and provide a command/script printing JSON on stdout—either shorthand:
   ```json
   {"percent": 82, "window": "5h", "reset_time": "2026-12-15T00:00:00Z", "models_summary": "Claude Code"}
   ```
   or full `groups` schema:
   ```json
   {
     "groups": [
       {
         "name": "Codex CLI",
         "models_summary": "GPT-5.2-Codex",
         "buckets": [
           {"id": "codex-5h", "name": "5-Hour", "window": "5h", "percent": 88, "reset_time": "2026-12-15T00:00:00Z"}
         ]
       }
     ]
   }
   ```

---

## Configuration Reference

### Menu Bar

| Setting | Default | Description |
| --- | --- | --- |
| **Menu bar layout** | `5-Hour & Weekly (Both)` | `Both`, `Icon + % + Bar`, `Icon + %`, `Icon Only`, or `Dual Group Mini-Bars` |
| **Show AI icon / style / size** | `true` / `Liquid Gradient` / `16px` | Toggle vector icon, pick from 4 SVG styles, set size (`12–24px`) |
| **Show percentage numbers / 5h & W labels** | `true` / `true` | Toggle tabular numerals and compact `5h` / `W` prefixes |
| **Show progress indicator / style** | `true` / `Horizontal Pill Bar` | Pill bars or circular progress ring around the icon |
| **5h & Weekly source / Primary metric** | `Lowest across all groups` | Track lowest overall, Gemini, or Claude & GPT |
| **Menu bar color** | `macOS Adaptive` | Accent when low, always semantic, or always monochrome |
| **Padding before / after / inner (px)** | `8` / `8` / `8` | Outer spacing (`0–48px`) and inner capsule padding (`2–24px`) |

### Popover & Polling

| Setting | Default | Description |
| --- | --- | --- |
| **Surface style** | `Auto (Tahoe Glass / Plasma Native)` | Auto-detect Tahoe Glass or force Stock Plasma 6 Native |
| **Bars / Numbers / 5h / Weekly / Models** | All `true` | Independently toggle each element inside the popover |
| **History sparkline / Burn-rate pace** | `true` / `true` | Show trend curve and depletion pace estimate per bucket |
| **Reset countdown / format** | `true` / `Relative countdown` | `Relative countdown`, `Clock time`, or `Both` |
| **Popover width / Polling interval** | `320px` / `5 min` | Card width (`260–460px`) and background refresh cadence (`1–120m`) |
| **Warning / Critical thresholds** | `25%` / `10%` | Thresholds for amber/red styling and desktop notifications |
| **Desktop notifications** | `true` (warn + crit) | One-shot `notify-send` alerts on threshold crossings |

---

## Development & Testing

```bash
# Run Python unit tests (providers, history, pace, notifications)
python3 -m unittest discover -s tests -v

# Lint QML files
qmllint-qt6 -I /usr/lib64/qt6/qml contents/ui/*.qml contents/config/config.qml
```

---

## License

Licensed under the [GNU General Public License v3.0 or later](LICENSE) (`GPL-3.0-or-later`).
