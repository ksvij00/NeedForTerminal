# NeedForTerminal

NeedForTerminal is a retro pseudo-3D racing game written in Python. It includes a colorful terminal version and a Tkinter windowed version. Both render a scrolling road, changing scenery, cars, and arcade-style racing modes.

## Features

- Four biomes: Coastal Highway, Desert Canyon, Night City, and Mountain Pass.
- Traffic, empty-road, and 600-metre rival race modes.
- Procedurally changing road curves and scenery.
- Terminal rendering with colored half-block characters.
- A separate pixel-art Tkinter interface.
- No third-party dependencies on macOS and most Linux systems.

## Requirements

- Python 3.6 or later (Python 3.10+ recommended).
- For the terminal game: a real terminal with `curses`, UTF-8, and ideally 256-color support. Use a terminal at least 50 columns wide and 20 rows high.
- For the windowed UI: Python's Tkinter module. It is included with many Python distributions; some Linux distributions package it separately.
- Windows: install curses support with `py -m pip install windows-curses` to use the terminal version.

## Run


## How to Play

### Menus

In the terminal game, use **W/S** or **Up/Down** to choose a map or mode and **Enter** to confirm. On the map screen, keys **1–4** select a map directly. Press **B** or **Esc** to go back from mode selection.

The windowed UI uses the same menu flow and keyboard navigation.

### Driving

| Key | Action |
|---|---|
| **A / D** or **Left / Right** | Steer |
| **W / S** or **Up / Down** | Increase / decrease speed |
| **P** | Pause or resume |
| **R** or **Enter** | Retry after a crash or race result |
| **M** | Return to map selection |
| **Q** | Quit |

In racing mode, finish the 600 m sprint before the AI rival. Collisions with the rival cost speed.

## Project Files

| File | Purpose |
|---|---|
| `main.py` | Small launcher for the terminal and Tkinter versions |
| `terminal.py` | Curses-based terminal game |
| `ui.py` | Tkinter pixel-art game window |
| `neon_run2.py` | Combined terminal/windowed implementation with additional camera and FPS options |
| `test_check.sh` | Shell script currently containing installation/launcher setup code; review before running |

The repository also contains `neon_run.py` references in some source comments; the current standalone UI file is `ui.py`.

## Troubleshooting

### `No module named curses`

On Windows, install `windows-curses`. On macOS/Linux, run the terminal version from a real terminal rather than an IDE output pane or notebook.

### Tkinter is unavailable

Install the Tkinter package provided by your operating system or use a Python distribution that includes Tk. The terminal version does not require Tkinter.

### The terminal display is clipped or garbled

Resize the terminal to at least 50×20, use a UTF-8 locale, and enable 256-color support if available. Terminal emulator support for Unicode half-block characters can affect the rendering.

### The launcher cannot find a game file

Run `main.py` from the project directory and keep `main.py`, `terminal.py`, and `ui.py` together. The launcher invokes the game files by their relative paths.

## License

No license file is currently included. Contact the project owner before redistributing the project if you need explicit reuse terms.
