<div align="center">

# 🏁 NeedForTerminal

### A neon-soaked, pseudo-3D arcade racer — right in your terminal.

**Dodge traffic. Chase the rival. Ride the road from coastlines to night city.**

[Play in your terminal](#quick-start) · [Install on macOS](#macos-installer) · [Install on Windows](#windows-installer) · [Controls](#controls)

</div>

---

NeedForTerminal is a small, dependency-light racing game written in Python. Pick a landscape, choose your drive, and weave down a scrolling road rendered in crisp terminal color or a standalone pixel-art window.

## ✨ At a glance

- **Two ways to play:** a colorful `curses` terminal racer or a Tkinter windowed edition.
- **Four changing landscapes:** Coastal Highway, Desert Canyon, Night City, and Mountain Pass.
- **Three modes:** dodge traffic, cruise an empty road, or race an AI rival over 600 metres.
- **Arcade details:** procedural curves, scrolling scenery, pixel cars, score and distance tracking, and a retro loading sequence.
- **No third-party packages** for macOS or Linux. Windows terminal play needs the small `windows-curses` package; the windowed edition uses Tkinter.

## 🚀 Quick start

### Requirements

- Python **3.8 or newer**.
- For the terminal game: a real terminal with UTF-8 and `curses`; a window of at least **50 columns × 20 rows** is recommended.
- For the windowed game: Python with **Tkinter** available.

### Run from a checkout

```bash
# Terminal edition (default)
python3 bin/main.py

# Windowed edition
python3 bin/main.py ui
```

You can also start either edition directly:

```bash
python3 bin/Terminal/main.py
python3 bin/UI/main.py
```

On Windows, use `py -3` in place of `python3`. The terminal edition requires `windows-curses`:

```powershell
py -3 -m pip install windows-curses
py -3 bin\main.py
```

> **Tip:** `curses` needs an interactive terminal. If you're launching from an editor, use its integrated terminal rather than the output pane.

## 📦 Installers

The installers copy the game to your user account; administrator access is not required. Run them from a fresh clone or downloaded project folder.

### macOS installer

```bash
bash installers/macos/install.sh
```

Installs the game under `~/Applications/NeedForTerminal` and creates two launchers there:

- `NeedForTerminal.command` — graphical Tkinter edition
- `NeedForTerminal-Terminal.command` — terminal edition

The installer checks for Python 3.8+ and reports if Tkinter is missing. No packages are installed or downloaded.

### Windows installer

Open PowerShell in the project folder and run:

```powershell
powershell -ExecutionPolicy Bypass -File .\installers\windows\install.ps1
```

Installs under `%LOCALAPPDATA%\Programs\NeedForTerminal`, creates Start Menu shortcuts, and adds a per-user `needforterminal` command for the graphical game plus `needforterminal-terminal` for the console game. To enable the Windows terminal edition, install its optional curses compatibility package:

```powershell
py -3 -m pip install windows-curses
```

The installer does not install Python or any Python packages. Python 3.8+ must already be installed; Tkinter must be included for the graphical edition.

## 🎮 Controls

| Action | Keys |
|---|---|
| Choose a map or mode | **W / S** or **↑ / ↓**, then **Enter** |
| Quick-select a map | **1–4** |
| Steer | **A / D** or **← / →** |
| Change speed | **W / S** or **↑ / ↓** |
| Pause / resume | **P** |
| Retry after a crash or race | **R** or **Enter** |
| Return to map selection | **M** |
| Go back in a menu | **B** or **Esc** |
| Quit | **Q** |

In racing mode, cross the 600 m finish line before the rival. A bump costs speed, so pick your line carefully.

## 🗺️ Landscapes & modes

| Landscape | Feel |
|---|---|
| Coastal Highway | Bright skies, rolling green, and a breezy cruise |
| Desert Canyon | Warm sunset colors and winding canyon roads |
| Night City | Neon rumble strips under a deep-purple sky |
| Mountain Pass | Cool alpine scenery and the sharpest curves |

The scenery changes as you drive; a new landscape rolls in every 800 metres. Choose **Traffic**, **Empty Road**, or **Racing** from the mode menu.

## 🧰 Project layout

```text
bin/
├── main.py             # Launcher: terminal by default; pass `ui` for Tkinter
├── Terminal/main.py    # Curses game
└── UI/main.py          # Tkinter pixel-art game
installers/
├── linux/install.sh    # Linux installer
├── macos/install.sh    # macOS user-level installer
└── windows/install.ps1 # Windows user-level installer
```

## 🛠️ Troubleshooting

**`No module named curses` on Windows**

Install the compatibility package with `py -3 -m pip install windows-curses`, then reopen the terminal.

**Tkinter is missing**

Install or select a Python distribution that includes Tk/Tkinter. The terminal edition does not need it.

**The terminal is clipped or the colors look off**

Resize to at least 50×20, use a UTF-8 terminal, and enable 256-color support if available. Unicode half-block rendering varies by terminal emulator.

## 📄 License

No license file is currently included. Please contact the project owner for reuse and redistribution terms.
