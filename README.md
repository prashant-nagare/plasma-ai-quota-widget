# AI Quota — KDE Plasma 6 Panel Widget

A native KDE Plasma 6 panel widget designed around **macOS Tahoe Liquid Glass** aesthetics for tracking live **Antigravity (`agy`)** AI agent quota usage directly from your top menu bar.

---

## Design Philosophy

- **Quiet & Glanceable:** Lives naturally in a macOS-style Plasma menu bar alongside Wi-Fi, Battery, and Control Center—matching Tahoe hover capsules, tabular `SF Pro Text` numerals, and adaptive wallpaper ink (`Tahoe.WallpaperInk`).
- **Semantic Clarity Without Noise:** Stays clean and unobtrusive during normal usage, shifting to macOS semantic accents (**amber** `#ff9f0a` below 25%, **red** `#ff3b30` below 10%) only when quota runs low (or always, if configured).
- **Liquid Glass Popover:** Clicking the widget opens a floating Tahoe Liquid Glass status menu (`16px` corner radius, specular top highlight, hairline dividers) with per-model-group breakdowns, animated pill bars, and live reset countdowns.
- **Non-Blocking & Offline-Resilient:** Runs `agy usage --json` asynchronously via Plasma's `executable` data source and caches the last valid snapshot at `~/.cache/plasma-ai-quota/state.json` so the bar renders immediately on login.

---

## Features

- **5-Hour & Weekly Dual Menu Bar Display:** View both `5h` and `W` limits side by side (e.g. `5h 92% · W 69%`) with optional inline pill bars, circular progress ring, or dual group mini-bars.
- **5 Menu Bar Layouts:**
  - `5-Hour & Weekly (Both)` *(default)*
  - `Icon + Percentage + Progress Bar`
  - `Icon + Percentage`
  - `Icon Only`
  - `Dual Group Mini-Bars` (Gemini top bar, Claude & GPT bottom bar)
- **4 Custom Vector AI Icons** (`12–24px` configurable):
  - **AI Sparkles (Liquid Gradient)** *(default)*
  - **AI Sparkles (Monochrome)** — adapts to wallpaper ink & low-quota colors
  - **AI Neural Chip (Monochrome)**
  - **AI Liquid Orb (Gradient)**
- **Configurable Spacing & Padding:** Independent **Padding before widget**, **Padding after widget**, and **Inner capsule padding** controls prevent overlap with neighboring panel applets.
- **Rich Popover Controls:** Toggle progress bars, percentage numbers, 5-hour/weekly buckets, included model names, reset format (`Relative countdown`, `Clock time`, or `Both`), popover width (`260–460px`), polling interval, and custom warning/critical thresholds.

---

## Requirements

- **KDE Plasma 6.6+** (`kpackagetool6`, Qt 6, KF6) — tested on Fedora 45 KDE Plasma 6.8.4 (Wayland)
- **Python 3** (standard library only, no third-party pip packages required)
- **Antigravity CLI (`agy`)** installed and signed in (`agy usage --json` working)
- **macOS Tahoe Liquid Glass KDE** QML module (`org.kde.mac.tahoe.launcher`), from [macos-tahoe-liquid-kde](https://github.com/lestercorderomurillo/macos-tahoe-liquid-kde)

---

## Installation

### 1. Clone and Install

```bash
git clone https://github.com/prashant-nagare/plasma-ai-quota-widget.git
cd plasma-ai-quota-widget
./install.sh
```

`install.sh` stages only `metadata.json` and `contents/` into a temporary directory and installs (or upgrades) `com.reaperg0d.aiquota` via `kpackagetool6`.

### 2. Add to Your Panel

1. Right-click your top panel and click **Enter Edit Mode**.
2. Click **Add Widgets…** and search for **AI Quota**.
3. Drag **AI Quota** onto your panel (for example, next to Wi-Fi, Battery, or System Tray).
4. Right-click the widget → **Configure AI Quota…** to customize layout, icon, bars, thresholds, and padding.

### Upgrading

```bash
cd plasma-ai-quota-widget
git pull
./install.sh
systemctl --user restart plasma-plasmashell
```

> Restarting `plasma-plasmashell` ensures Plasma flushes its in-memory QML cache and picks up UI updates immediately.

### Preview Standalone (Without Adding to Panel)

```bash
plasmawindowed com.reaperg0d.aiquota
```

### Uninstall

```bash
./install.sh --uninstall
```

---

## Configuration Reference

### Menu Bar Settings

| Setting | Default | Description |
| --- | --- | --- |
| **Menu bar layout** | `5-Hour & Weekly (Both)` | Choose between `Both`, `Icon + % + Bar`, `Icon + %`, `Icon Only`, or `Dual Group Mini-Bars` |
| **Show AI icon** | `true` | Toggle the AI vector glyph in the bar |
| **AI icon style** | `AI Sparkles (Liquid Gradient)` | Select from 4 built-in SVG icons |
| **Icon size (px)** | `16` | Icon size from `12` to `24` px |
| **Show percentage numbers** | `true` | Toggle tabular numeric percentages in the bar |
| **Show 5h / W labels** | `true` | Toggle compact `5h` and `W` prefixes in `Both` mode |
| **Show progress indicator** | `true` | Toggle menu bar pill bars or circular ring |
| **Progress style** | `Horizontal Pill Bar` | `Horizontal Pill Bar` or `Circular Ring Around Icon` |
| **5h & Weekly source** | `Lowest across all groups` | Track lowest overall, `Gemini Models`, or `Claude & GPT models` |
| **Menu bar color** | `macOS Adaptive` | Accent color only when low, always semantic, or always monochrome |
| **Padding before / after (px)** | `8` / `8` | Outer panel spacing (`0–48` px) before and after the widget |
| **Inner capsule padding (px)** | `8` | Horizontal padding (`2–24` px) inside the hover pill |

### Popover & Polling Settings

| Setting | Default | Description |
| --- | --- | --- |
| **Show progress bars / numbers** | `true` / `true` | Toggle progress bars and right-aligned percentages inside the popover |
| **Show 5-hour / weekly limits** | `true` / `true` | Independently show or hide 5-hour and weekly quota rows |
| **Show included model names** | `true` | Display model list caption under each group |
| **Reset format** | `Relative countdown` | `Relative countdown`, `Clock time`, or `Both` |
| **Popover width (px)** | `320` | Popover card width (`260–460` px) |
| **Refresh every (min)** | `5` | Background polling interval (`1–120` min) |
| **Auto-refresh when opening** | `true` | Refresh on popover open if the snapshot is over 1 minute old |
| **Warning / Critical thresholds** | `25%` / `10%` | Thresholds for amber (`#ff9f0a`) and red (`#ff3b30`) indicators |
| **`agy` CLI command** | `agy` | Command name or absolute path to the `agy` binary |

---

## Project Structure & Extending to Other AI Agents

```text
plasma-ai-quota-widget/
├── metadata.json                         # Plasma 6 Applet manifest
├── install.sh                            # Clean staging installer / upgrader
├── LICENSE                               # GPL-3.0-or-later
└── contents/
    ├── config/
    │   ├── config.qml                    # Settings categories
    │   └── main.xml                      # KConfigXT schema & defaults
    ├── scripts/
    │   └── fetch_quota.py                # CLI runner, JSON normalizer & cache
    └── ui/
        ├── main.qml                      # Panel button, RowLayout & Tahoe popup
        ├── QuotaView.qml                 # Liquid Glass popover UI
        ├── QuotaGlyph.qml                # SVG icon + optional progress ring
        ├── QuotaBar.qml                  # Animated macOS pill progress bar
        ├── QuotaStyle.js                 # Colors, fonts & time/metric helpers
        ├── ConfigGeneral.qml             # Menu Bar settings page
        ├── ConfigPopover.qml             # Popover & Polling settings page
        └── icons/                        # Custom 24x24 vector SVG AI icons
```

Because `main.qml` and `QuotaView.qml` consume a normalized JSON structure from `contents/scripts/fetch_quota.py`, you can extend the widget to track additional AI tools by emitting additional entries in `groups`:

```json
{
  "ok": true,
  "stale": false,
  "from_cache": false,
  "error": "",
  "provider": "antigravity",
  "fetched_at": 1797258759273,
  "groups": [
    {
      "name": "Gemini Models",
      "short_name": "Gemini",
      "models_summary": "Gemini 4 Neon, Gemini 4 Carbon, ...",
      "buckets": [
        { "id": "gemini-5h", "window": "5h", "percent": 92, "reset_time": "2026-12-14T19:12:36Z" },
        { "id": "gemini-weekly", "window": "weekly", "percent": 69, "reset_time": "2026-12-20T16:15:11Z" }
      ]
    }
  ]
}
```

---

## Troubleshooting

- **Widget shows `--` or `CLI not found: agy`:**
  Verify `agy usage --json` works in your terminal and that you are logged in (`agy login`). If `agy` is installed outside `~/.local/bin` or `/usr/local/bin`, set its full path under **Configure AI Quota → Popover & Polling → `agy` CLI command**.
- **Changes after `./install.sh` don't appear in the panel:**
  Restart Plasma Shell so cached QML reloads: `systemctl --user restart plasma-plasmashell`.
- **Inspect runtime logs:**
  ```bash
  journalctl --user -u plasma-plasmashell -f | grep -i aiquota
  ```

---

## License

Licensed under the [GNU General Public License v3.0 or later](LICENSE) (`GPL-3.0-or-later`).
