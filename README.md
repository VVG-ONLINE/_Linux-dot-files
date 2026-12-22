# Personal Linux Dotfiles & i3wm Setup

A highly customized, portable, and secure Linux environment configuration centered around `i3wm`, `Polybar`, and a unified `Orchis-Dark` aesthetic. This repository is designed to be deployed across multiple machines with minimal manual intervention.

## ✨ Key Features

*   **Dynamic Hardware Detection**: Configuration logic (via external setup scripts) that automatically detects network interfaces, displays, and hardware profiles to ensure seamless setup on different machines.
*   **Unified Theming**: Implements a consistent dark theme across GTK and Qt applications using the `Orchis-Dark` color scheme.
*   **Secure Secret Management**: Designed to work with dynamic secret generation (using `openssl`) for Docker services and other sensitive credentials, ensuring no plaintext passwords are committed.
*   **High Portability**: Includes a `bootstrap.sh` utility to resolve machine-specific absolute paths, specifically addressing limitations in Qt configuration files.
*   **Modular Status Bar**: A feature-rich `Polybar` setup with custom modules for weather, clipboard management, and system monitoring.

## 🛠 Software Stack

| Category | Software | Notes |
| :--- | :--- | :--- |
| **Window Manager** | `i3wm` | Tiling window manager |
| **Status Bar** | `Polybar` | Custom modules & shell scripts |
| **Launcher** | `Rofi` | Application & command launcher |
| **Theming (Qt)** | `qt5ct` / `qt6ct` | Orchestrates Orchis-Dark for Qt apps |
| **Editors** | `Zed` / `VS Code` | Modern development environments |
| **Shell** | `bash` | Customized with optimized `.bashrc` |

## 🚀 Installation & Deployment

### Prerequisites

Ensure the following packages are installed on your system (see `requirements.txt` for a full list):
*   `i3-wm`, `polybar`, `rofi`
*   `qt5ct`, `qt6ct`
*   `fonts-ibm-plex`, `fonts-eb-garamond`, MesloLGS Nerd Font (AUR/manual)
*   `python3-pyfiglet`
*   `stow` (**required** — the installer uses GNU Stow)
*   `git`

### Step-by-Step Setup

1.  **Clone the repository:**
    ```bash
    git clone <your-repo-url> ~/.dotfiles
    cd ~/.dotfiles
    ```

2.  **Run the setup** (verifies dependencies, fixes Qt color-scheme paths):
    ```bash
    make setup
    ```

3.  **Install the symlinks** (run setup *before* install so path fixes apply to the repo files directly):
    ```bash
    make install
    ```

4.  **Remove symlinks** (if ever needed):
    ```bash
    make clean
    ```

## 📂 Directory Structure

```text
.
├── .bashrc              # Shell environment & aliases
├── .profile             # Login shell environment (QT_QPA_PLATFORMTHEME etc.)
├── .Xresources          # X11 resource defaults
├── .xinitrc / .xprofile # X session startup
├── .config/             # Application configurations
│   ├── i3/              # i3wm window manager config
│   ├── polybar/         # Status bar config & custom modules
│   │   └── modules/     # Individual Polybar module definitions
│   ├── qt5ct/           # Qt5 theming (Orchis-Dark)
│   ├── qt6ct/           # Qt6 theming (Orchis-Dark)
│   ├── rofi/            # Rofi launcher themes
│   └── ...              # Other application configs
├── .local/share/        # Local data (wallpapers)
├── .pi/                 # Pi agent configuration
├── scripts/             # Environment management & utility scripts
│   ├── setup-i3wm.sh    # Main i3wm setup utility (staged installer)
│   └── toggle-monitor.sh # Monitor layout toggle (machine-specific: DP-4/HDMI-0)
├── .stow-local-ignore   # Excludes non-dotfiles from stowing
├── bootstrap.sh         # Dependency check + Qt path fixup utility
├── Makefile             # Automation for install/setup/clean
├── requirements.txt     # List of system dependencies
└── README.md            # Documentation
```

## 🔍 Technical Implementation Details

### Qt Theming & The `bootstrap.sh` Necessity
The `qt5ct` and `qt6ct` configuration files store the `color_scheme_path` as an absolute path. Because these tools do not expand the tilde (`~`) character, the committed files contain the absolute path of the original machine. The `bootstrap.sh` script uses `sed` to dynamically update these paths to match the current user's `$HOME`.

### Polybar Customization
The Polybar configuration is modular. Custom functionality is achieved through shell scripts located in `.config/polybar/`, including:
*   `weather.sh`: Fetches real-time weather data.
*   `clipboard-open.sh`: Integrates clipboard management.
*   `powermenu.sh`: Provides a clean UI for system power actions.

## 📜 License
MIT — see [LICENSE](LICENSE).
