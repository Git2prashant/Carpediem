# Carpediem — Make Time Count

A local-first focus timer and session analytics app available as both a **zero-dependency web app** and a **native macOS desktop app** (`Carpediem.app`).

---

## Features
![Carpediem Demo](assets/demo.gif)

### Overview & Focus Timer
![Overview](assets/overview.jpg)
* **Flexible Focus Sessions**: Quick presets (`15m`, `25m`, `30m`, `45m`, `60m`) or custom hours/minutes.
* **Focus Intent & Topic Cards**: Tag each session with a topic (e.g., `DSA`, `Development`, `Reading`) or create reusable **Focus Routines & Templates**.
* **Today & Weekly Stats**: Live tracking of focused time today, completed session count, weekly total, and daily average.

### Sessions — Focus Heatmap
![Sessions Heatmap](assets/sessions.jpg)
* **Squarified Treemap Visualization**: Every topic and session is sized proportionally to the time invested.
* **Two View Modes**:
  * **Topics & Sessions**: Nested treemap grouping sessions inside their topic blocks.
  * **Topics**: Macro view showing each topic's total focus time and percentage share.
* **Period Filters & Drill-Down**: Filter by `All time`, `Month`, `Week`, or `Today`, hover for session details, and click any block to inspect its session history.
* **JSON Backup**: Export and import your full session history (`carpediem-backup-*.json`).

### Insights
![Insights](assets/insights.jpg)
* **Focus Progression Chart**: Interactive spline area chart across `Week`, `Month`, `Last month`, and `All time` with hover crosshairs and day-over-day deltas.
* **When You Focus Best**: Breaks down your focus across 6 time-of-day windows (`Early Morning` through `Late Night`) and highlights your peak productivity window.

### Trends
![Trends](assets/trends.jpg)
* **Time Spent by Card**: Interactive donut chart and breakdown list by topic.
* **Period Comparisons**: Compare today vs. yesterday, this week vs. last week, and this month vs. last month.
* **Baseline & Week-over-Week Charts**: Daily focus bars against your 7-day/monthly average baseline, plus side-by-side daily comparison against the previous week.

### macOS Native Integration (`FocusMeasureMac`)
* **Menu Bar Countdown**: Live `NSStatusItem` timer with pause/resume state right in the macOS status bar.
* **Native Notifications & Sound**: Delivers macOS notifications and plays the system `Glass` chime (alongside a synthesized Web Audio chime) when a session completes.
* **Frameless Window**: Custom header drag region with full support for macOS traffic lights, light/dark mode, and persistent WebKit storage.

---

## Getting Started

### Web App
Open [index.html](index.html) directly in any modern browser — no build step or server required.

### macOS App
Requires **Swift 6** and the **macOS SDK** (macOS 13.0+).

```sh
cd FocusMeasureMac
./build-app.sh
open build/Carpediem.app
```

> **Note**: When updating [index.html](index.html), copy it to `FocusMeasureMac/Sources/FocusMeasure/Web/index.html` before running `./build-app.sh` so the macOS bundle picks up the changes:
> ```sh
> cp index.html FocusMeasureMac/Sources/FocusMeasure/Web/index.html
> cd FocusMeasureMac && ./build-app.sh
> ```

---

## Project Structure

```text
.
├── index.html                          # Standalone web application (HTML/CSS/JS)
├── README.md                           # Project documentation
└── FocusMeasureMac/
    ├── Package.swift                   # Swift Package Manager manifest (macOS 13+)
    ├── Info.plist                      # App bundle metadata (com.stilltime.focusmeasure)
    ├── build-app.sh                    # Compiles Swift shell, generates icons, builds .app
    ├── make-icon.swift                 # Procedural icon generator
    ├── make-icns.py                    # Packages iconset into AppIcon.icns
    └── Sources/FocusMeasure/
        ├── FocusMeasureApp.swift       # SwiftUI + WKWebView + StatusBar + Notifications
        └── Web/index.html              # Bundled copy of the web app
```

---

## Data & Privacy

* **100% Local**: All sessions, routines, topic cards, and preferences are stored locally in `localStorage` (or WebKit's persistent data store on macOS).
* **No Backend or Tracking**: No accounts, analytics trackers, or external network requests.
* **Portable Backups**: Use **Export backup** / **Import backup** in the **Sessions** tab to move or back up your data as JSON.
