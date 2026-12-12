<div align="center">

<img src="docs/screenshots/icon.png" alt="Antigravity Desktop Notifier" width="112" />

# Antigravity Desktop Notifier (`agy-notify`)

**Stop babysitting concurrent Antigravity agents.**  
Event-driven native desktop notifications, audio alerts, and webhooks for **macOS**, **Windows**, and **Linux**.

[![Platforms](https://img.shields.io/badge/platforms-macOS%20%7C%20Windows%20%7C%20Linux-2563eb)](#platform-dispatch-matrix)
[![Dependencies](https://img.shields.io/badge/dependencies-zero%20external-10b981)](#core-capabilities)
[![Architecture](https://img.shields.io/badge/architecture-event--driven%20hooks-f97316)](#how-it-works)
[![Python](https://img.shields.io/badge/python-3.9%2B-3776ab)](#installation)

[Demo](#-demo) • [Snapshots](#-snapshots) • [Quick Start](#-installation) • [CLI Reference](#-cli-reference) • [Configuration](#-configuration)

</div>

---

## Why `agy-notify`?

Google Antigravity doesn't ship built-in desktop notifications. When you run multiple Antigravity sessions concurrently across workspaces, you either waste focus constantly switching tabs to check progress—or an agent sits blocked waiting on a permission prompt or an `ask_question` input.

`agy-notify` solves this without heavy background polling. It plugs directly into Antigravity's native lifecycle hooks (`PreToolUse` and `Stop`) and dispatches branded OS notifications in **~17 ms** the instant an agent needs your attention or finishes a turn.

---

## 🎬 Demo

<div align="center">

![Antigravity Desktop Notifier Demo](docs/screenshots/demo.gif)

**[▶ Watch full 720p MP4 demo with soundtrack & UI chimes](docs/media/agy-notify-demo.mp4)**

</div>

---

## 📸 Snapshots

| Native OS Banners & Overview | Diagnostics, Live Test & Metrics |
| :---: | :---: |
| ![Showcase](docs/screenshots/showcase.png) | ![CLI Diagnostics and Metrics](docs/screenshots/cli-metrics.png) |

<details>
<summary><strong>View Hook Architecture Diagram & Raw CLI Capture</strong></summary>

<br/>

![Hook Architecture](docs/screenshots/architecture.png)

![agy-notify CLI output](docs/screenshots/cli.svg)

</details>

---

## ✨ Core Capabilities

- **Zero-Polling Hook Integration**: Hooks directly into Antigravity's `PreToolUse` and `Stop` JSON stdin/stdout lifecycle loop—zero background CPU waste.
- **Zero External Dependencies**: Runs on pure Python 3.9+ standard library and built-in OS notification dispatchers.
- **Official Brand Assets**: High-resolution Antigravity icons on macOS (native `.app` bundle), Windows 10/11 (Toast `appLogoOverride`), and Linux (`notify-send -i`).
- **Four Lifecycle Triggers**:
  | Event | Hook Trigger | When It Fires |
  | :--- | :--- | :--- |
  | **Permission Required** | `PreToolUse` | Before `run_command` sandbox elevation or tool approval prompts |
  | **Input Needed** | `PreToolUse` | When `ask_question` pauses execution waiting for your response |
  | **Task Completed** | `Stop` | On `NO_TOOL_CALL` termination when the agent finishes its turn |
  | **Execution Error** | `Stop` | On runtime `ERROR` or invocation step limits (`MAX_INVOCATIONS`) |
- **Built-in Diagnostics (`doctor`)**: Verifies OS environment, Python runtime, notification dispatcher, audio backend, icon assets, storage permissions, and hook registration.
- **Metrics & Audit Ledger (`metrics`, `history`)**: Records every dispatched event and delivery latency to a local append-only JSONL ledger.
- **Smart Noise Control**: Configurable duplicate suppression cooldown, **Quiet Hours** audio muting, optional spoken voice announcements, and IDE window focus-on-alert.
- **Remote Webhooks**: Asynchronous non-blocking forwarding to **Slack**, **Discord**, **ntfy**, or any custom HTTP endpoint.

---

## 🧠 How It Works

1. **Lifecycle Hook Fires** — Antigravity invokes `agy-notify hook` on `PreToolUse` or `Stop`, passing the event payload via `stdin`.
2. **Event Classification & Policy** — `agy-notify` classifies the event, applies cooldown deduplication and Quiet Hours rules, logs telemetry to `~/.config/antigravity-notifier`, and returns `{"decision": "allow"}` on `stdout`.
3. **Native Dispatch + Webhook** — Sends a native desktop banner + audio cue via the OS subsystem and forwards asynchronously to any configured webhook.

---

## 📦 Download Prebuilt Binaries

Prebuilt standalone executables are attached to every [GitHub Release](../../releases):

| Platform | Release Archive |
| :--- | :--- |
| **macOS** (Apple Silicon, `arm64`) | `agy-notify-<version>-macos-arm64.tar.gz` |
| **Windows** (`x86_64`) | `agy-notify-<version>-windows-x86_64.zip` |
| **Linux** (`x86_64`) | `agy-notify-<version>-linux-x86_64.tar.gz` |

Each archive includes a `.sha256` checksum. Extract the archive and run `./agy-notify install` (`agy-notify.exe install` on Windows). Keep the `assets/` folder (and `bin/Antigravity Notifier.app` on macOS) next to the executable.

---

## 🚀 Installation

### macOS / Linux

Run inside the repository root:

```bash
chmod +x install.sh && ./install.sh
```

### Windows (PowerShell)

Run inside the repository root:

```powershell
.\install.ps1
```

The installer registers the lifecycle hook in `~/.gemini/config/hooks.json` (backing up any existing file to `hooks.json.bak`), runs `agy-notify doctor`, and dispatches a live test notification.

---

## 🖥 Platform Dispatch Matrix

| Platform | Notification Dispatcher | Icon Strategy | Audio Subsystem |
| :--- | :--- | :--- | :--- |
| **macOS** | Native Notification Center via `Antigravity Notifier.app` | Embedded `AppIcon.icns` bundle | `/usr/bin/afplay` (`Glass`, `Hero`, `Ping`, `Basso`) |
| **Windows** | WinRT XML Toast via PowerShell | `<image placement="appLogoOverride" src="icon.png"/>` | Windows System Sound Events (`ms-winsoundevent`) |
| **Linux** | Freedesktop `notify-send` | `notify-send -i assets/icon.png` | `paplay` (PulseAudio), `pw-play` (PipeWire), `aplay` |

---

## 🛠 CLI Reference

### Verification & Telemetry

```bash
# Run full environment and hook diagnostics
agy-notify doctor

# Display hook registration status and active configuration
agy-notify status

# View aggregate delivery rate and event counts
agy-notify metrics

# View recent notification audit history with dispatch latency
agy-notify history --limit 20
```

### Testing Notifications

```bash
# Dispatch all 4 sample lifecycle notifications sequentially
agy-notify test all

# Dispatch an individual event type
agy-notify test permission
agy-notify test input
agy-notify test complete
agy-notify test error
```

### Hook Management

```bash
# Register globally across all workspaces (~/.gemini/config/hooks.json)
agy-notify install

# Register scoped to the current workspace (.agents/hooks.json)
agy-notify install --workspace

# Remove registered hook
agy-notify uninstall
```

---

## ⚙ Configuration

Settings are persisted at `~/.config/antigravity-notifier/config.json`:

```bash
# Inspect current configuration
agy-notify config list

# Enable quiet hours (mute audio from 22:00 to 08:00)
agy-notify config set quiet_hours.enabled true
agy-notify config set quiet_hours.start 22:00
agy-notify config set quiet_hours.end 08:00

# Forward alerts asynchronously to Slack, Discord, or ntfy
agy-notify config set webhook_url "https://hooks.slack.com/services/..."

# Enable spoken voice announcements
agy-notify config set voice_enabled true

# Automatically focus the Antigravity IDE window on notification
agy-notify config set focus_window_on_alert true

# Adjust duplicate event suppression cooldown (seconds)
agy-notify config set cooldown_seconds 5
```

---

## 🧹 Uninstallation

### macOS / Linux

```bash
chmod +x uninstall.sh && ./uninstall.sh
```

### Windows (PowerShell)

```powershell
.\uninstall.ps1
```

Both uninstallers remove the hook entry from `~/.gemini/config/hooks.json` (and workspace `.agents/hooks.json` if present or specified via `--workspace` / `-Workspace`), delete the `~/.local/bin/agy-notify` symlink, remove configuration/logs/history in `~/.config/antigravity-notifier`, and clean up temporary runtime files. Pass `--keep-config` (macOS/Linux) or `-KeepConfig` (Windows) to preserve `~/.config/antigravity-notifier`.

---

## 📁 Project Structure

```text
.
├── assets/                       # Branded icons (icon.png, icon.icns, icon.ico)
├── bin/
│   ├── agy-notify                # CLI entrypoint and lifecycle hook handler
│   ├── agy-notify.bat            # Windows cmd launcher
│   └── Antigravity Notifier.app/ # macOS branded Notification Center applet
├── docs/
│   ├── media/                    # Full demo video (agy-notify-demo.mp4)
│   └── screenshots/              # README snapshots, animated GIF, and CLI SVG
├── lib/                          # Compatibility shim package re-exporting src/agy_notify
├── packaging/                    # PyInstaller release entrypoint
├── src/agy_notify/
│   ├── backends/                 # Platform backends (macos.py, windows.py, linux.py)
│   ├── cli.py                    # CLI commands & argument parser
│   ├── config.py                 # Config schema & persistence
│   ├── cooldown.py               # Duplicate suppression window
│   ├── doctor.py                 # System & hook diagnostic suite
│   ├── hooks.py                  # Antigravity PreToolUse / Stop stdin/stdout handler
│   ├── installer.py              # Safe hooks.json registration with backups
│   ├── metrics.py                # JSONL audit ledger & delivery telemetry
│   ├── notifier.py               # Core notification orchestrator
│   ├── quiet.py                  # Quiet hours schedule evaluator
│   └── webhook.py                # Async HTTP webhook dispatcher
├── install.sh / install.ps1      # Automated installers
├── uninstall.sh / uninstall.ps1  # Automated uninstallers
└── test_suite.py                 # Unit test suite
```

---

## 🧪 Running Tests & Cutting Releases

```bash
python test_suite.py
```

Pushing a `v*.*.*` tag triggers `.github/workflows/release.yml` to run tests, build standalone binaries for macOS (`arm64`), Windows (`x86_64`), and Linux (`x86_64`) via PyInstaller, smoke-test each build, and publish release archives with `.sha256` checksums:

```bash
git tag v1.0.0
git push origin v1.0.0
```
