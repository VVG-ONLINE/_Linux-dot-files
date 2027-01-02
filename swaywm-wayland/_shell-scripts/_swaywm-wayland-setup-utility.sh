#!/usr/bin/env bash
# ============================================================================
#  VVG ONLINE  //  DUAL-ENVIRONMENT DESKTOP ORCHESTRATOR
#  // ACCESS THE FUTURE
#
#  Interactive menu-driven tool to install and configure both i3wm (X11) and
#  Sway (Wayland) on Debian/Ubuntu/Fedora Linux.
#
#  Usage:  bash _swaywm-wayland-setup-utility.sh [--remove]
#          (no flag: interactive menu — run all stages or any single stage)
#
#  Flags:
#    --remove   Uninstall packages, restore from latest backup, remove sessions
#
#  Version: v2.1.2 (2026-12-31) — Wayland audit fixes: waybar config renamed
#  to 'config' (0.9.x ignores config.jsonc) + 'sway/workspaces' module name;
#  session .desktop files corrected to Type=Application per desktop-entry
#  spec (matching Debian originals). v2.1.1: SIGPIPE-safe font detection.
#  v2.1: single package lists (APT_PKGS/DNF_PKGS), verified font sources +
#  fc-list detection, rofi via XWayland (no rofi-wayland on Debian),
#  xfce4-popup-clipman, self-contained Sway clipboard history, native
#  display modes, valid picom/rofi/polybar syntax, strict-ASCII labels,
#  valid --remove purge flow.
#
#  Stages:
#    Stage 0: Pre-flight Audit
#    Stage 1: Core Engine Installation
#    Stage 2: VVG Design Injection
#    Stage 3: Configuration Deployment
#    Stage 4: Session Registration
#    Stage 5: Verification & Cleanup
# ============================================================================
set -euo pipefail

# ────────────────────────────────────────────────────────────────────────────
#  Terminal-Core Aesthetic — VVG ONLINE Design Tokens
# ────────────────────────────────────────────────────────────────────────────

C_YELLOW='\033[38;5;221m'     # #ffdd33 — Primary Accent
C_BG_DARK='\033[48;5;232m'    # #0a0a0a
C_WHITE='\033[97m'             # #ffffff
C_GRAY='\033[38;5;244m'        # muted / subtext
C_GREEN='\033[38;5;40m'        # success
C_RED='\033[38;5;196m'         # error / missing
C_CYAN='\033[38;5;81m'         # info
C_RESET='\033[0m'

# ────────────────────────────────────────────────────────────────────────────
#  Paths
# ────────────────────────────────────────────────────────────────────────────

I3_CONFIG="$HOME/.config/i3/config"
SWAY_CONFIG="$HOME/.config/sway/config"
POLYBAR_DIR="$HOME/.config/polybar"
WAYBAR_DIR="$HOME/.config/waybar"
ROFI_DIR="$HOME/.config/rofi"
ALACRITTY_DIR="$HOME/.config/alacritty"
FONTS_DIR="$HOME/.local/share/fonts"

# ────────────────────────────────────────────────────────────────────────────
#  Package lists — single source of truth (install, audit, --remove all use these)
#
#  Notes:
#  - Debian bookworm's rofi (1.7.x) has NO native Wayland backend, so rofi runs
#    via XWayland under Sway — hence 'xwayland' in the apt list. There is no
#    'rofi-wayland' package on Debian/Ubuntu; do not add it back.
#  - Font packages verified: Debian fonts-ibm-plex (includes Mono/Sans) +
#    fonts-ebgaramond; Fedora ibm-plex-mono-fonts / ibm-plex-sans-fonts +
#    eb-garamond-fonts.
# ────────────────────────────────────────────────────────────────────────────

APT_PKGS="xserver-xorg xwayland i3-wm sway alacritty rofi polybar waybar picom xfce4-clipman wl-clipboard dunst xsettingsd jq xclip i3lock unzip imv"
DNF_PKGS="xorg-x11-server-Xorg i3 sway alacritty rofi polybar waybar picom xfce4-clipman-plugin wl-clipboard dunst xsettingsd jq xclip i3lock unzip imv"
APT_FONT_PKGS="fonts-ibm-plex fonts-ebgaramond"
DNF_FONT_PKGS="ibm-plex-mono-fonts ibm-plex-sans-fonts eb-garamond-fonts"

# ────────────────────────────────────────────────────────────────────────────
#  Log file setup
# ────────────────────────────────────────────────────────────────────────────

LOG_UUID="$(uuidgen 2>/dev/null || cat /proc/sys/kernel/random/uuid 2>/dev/null || date +%s)"
LOG_FILE="$HOME/_public/_logs/_vvg-desktop-setup-log-${LOG_UUID}.txt"
mkdir -p "$(dirname "$LOG_FILE")"

_log() {
    local text
    text="$(printf '%s\n' "$*" | sed 's/\x1b\[[0-9;]*[a-zA-Z]//g')"
    printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$text" >> "$LOG_FILE"
}

# ────────────────────────────────────────────────────────────────────────────
#  Helpers
# ────────────────────────────────────────────────────────────────────────────

cecho() {
    printf "${1}${2}${C_RESET}\n"
    _log "${2}"
}

header() {
    printf "\n${C_YELLOW}  ── ${1} ──${C_RESET}\n"
    _log "── ${1} ──"
}

status_icon() {
    local fn="$1"
    shift
    if "$fn" "$@"; then
        printf "${C_GREEN}✓${C_RESET}"
    else
        printf "${C_RED}✗${C_RESET}"
    fi
}

sudo_run() {
    if command -v sudo &>/dev/null; then
        sudo "$@"
    else
        cecho "$C_RED" "sudo not available — run this as root or install sudo"
        return 1
    fi
}

command_exists() {
    command -v "$1" &>/dev/null
}

pkg_installed() {
    case "$PKG_MGR" in
        apt) dpkg -l "$1" 2>/dev/null | grep -q '^ii' ;;
        dnf) rpm -q "$1" &>/dev/null ;;
    esac
}

# Font presence check. Deliberately does NOT use 'fc-list | grep -q':
# fc-list emits 800+ lines (> pipe buffer); grep -q exits on first match,
# SIGPIPEs fc-list (exit 141), and under 'set -o pipefail' that fakes a
# negative. Capture first, then match in pure bash (case-insensitive).
font_present() {
    local out
    out="$(fc-list 2>/dev/null || true)"
    [[ "${out,,}" == *"${1,,}"* ]]
}

# ────────────────────────────────────────────────────────────────────────────
#  Distribution Detection
# ────────────────────────────────────────────────────────────────────────────

detect_distro() {
    if [[ -f /etc/os-release ]]; then
        . /etc/os-release
        DISTRO_ID="$ID"
        DISTRO_LIKE="${ID_LIKE:-}"
    else
        cecho "$C_RED" "[!] Cannot detect distribution — /etc/os-release missing"
        exit 1
    fi

    case "$DISTRO_ID" in
        debian|ubuntu)
            PKG_MGR="apt"
            # No --no-install-recommends: desktop X needs recommended driver packages
            INSTALL_CMD="apt install -y"
            PKGS="$APT_PKGS"
            FONT_PKGS="$APT_FONT_PKGS"
            ;;
        fedora)
            PKG_MGR="dnf"
            INSTALL_CMD="dnf install -y"
            PKGS="$DNF_PKGS"
            FONT_PKGS="$DNF_FONT_PKGS"
            ;;
        *)
            cecho "$C_RED" "[!] Unsupported distribution: $DISTRO_ID"
            exit 1
            ;;
    esac
}

detect_distro

# ────────────────────────────────────────────────────────────────────────────
#  Stage 0: Pre-flight Audit
# ────────────────────────────────────────────────────────────────────────────

stage_0_preflight() {
    header "Stage 0: Pre-flight Audit"

    cecho "$C_CYAN" "[*] Detected distribution: $DISTRO_ID"

    # Backup existing configs
    local backup_dir="$HOME/.config/vvg-backups/$(date +%Y%m%d-%H%M%S)"
    mkdir -p "$backup_dir"

    for dir in i3 sway polybar waybar rofi alacritty; do
        if [[ -d "$HOME/.config/$dir" ]]; then
            cecho "$C_CYAN" "[*] Backing up ~/.config/$dir -> $backup_dir/$dir"
            cp -r "$HOME/.config/$dir" "$backup_dir/"
        fi
    done

    cecho "$C_GREEN" "[✓] Pre-flight audit complete."
}

# ────────────────────────────────────────────────────────────────────────────
#  Stage 1: Core Engine Installation
# ────────────────────────────────────────────────────────────────────────────

stage_1_install() {
    header "Stage 1: Core Engine Installation"

    if [[ "$PKG_MGR" == "apt" ]]; then
        cecho "$C_CYAN" "[*] Updating package lists..."
        sudo_run apt update -qq
    fi

    # Single package list per distro (defined near the top of this script).
    # Note: 'rofi-wayland' does not exist on Debian/Ubuntu — Debian's rofi runs
    # under Sway via XWayland, which is why 'xwayland' is in the list.
    cecho "$C_CYAN" "[*] Installing packages..."
    # shellcheck disable=SC2086
    sudo_run $INSTALL_CMD $PKGS

    cecho "$C_GREEN" "[✓] Core engine installation complete."
}

# ────────────────────────────────────────────────────────────────────────────
#  Stage 2: VVG Design Injection
# ────────────────────────────────────────────────────────────────────────────

stage_2_design() {
    header "Stage 2: VVG Design Injection"

    cecho "$C_CYAN" "[*] Installing IBM Plex + EB Garamond fonts..."
    mkdir -p "$FONTS_DIR"

    # 1) Preferred: distro font packages (verified names — see FONT_PKGS above)
    # shellcheck disable=SC2086
    if sudo_run $INSTALL_CMD $FONT_PKGS; then
        cecho "$C_GREEN" "[✓] Distro font packages installed"
    else
        cecho "$C_YELLOW" "[!] Distro font packages unavailable — trying GitHub fallback"
    fi

    # 2) Fallback: download IBM Plex from the official IBM/plex releases.
    #    Detection uses font_present (fc-list based; fc-cache prints no names).
    #    Zip layout verified: <family>/fonts/complete/ttf/*.ttf

    install_font_zip() {
        local url="$1" fam="$2"
        if font_present "$fam"; then
            cecho "$C_CYAN" "[*] $fam already present — skipping download"
            return 0
        fi
        local tmp_zip dest
        tmp_zip="$(mktemp /tmp/vvg-font-XXXXXX.zip)"
        dest="$(mktemp -d)"
        cecho "$C_CYAN" "[*] Downloading $fam..."
        if curl -fsSL "$url" -o "$tmp_zip" && command_exists unzip; then
            unzip -oq "$tmp_zip" -d "$dest"
            find "$dest" -path '*/ttf/*' -name '*.ttf' -exec cp {} "$FONTS_DIR/" \;
            cecho "$C_GREEN" "[✓] $fam installed from GitHub release"
        else
            cecho "$C_RED" "[!] $fam download failed — install manually if needed"
        fi
        rm -rf "$dest" "$tmp_zip"
    }

    install_font_zip "https://github.com/IBM/plex/releases/download/%40ibm/plex-mono%402.5.0/ibm-plex-mono.zip" "IBM Plex Mono"
    install_font_zip "https://github.com/IBM/plex/releases/download/%40ibm/plex-sans%401.3.6/ibm-plex-sans.zip" "IBM Plex Sans"

    # 3) EB Garamond (optional/editorial): no verified upstream mirror — package only
    if ! font_present "EB Garamond"; then
        cecho "$C_YELLOW" "[!] EB Garamond not found — optional font; install the distro package if needed"
    fi

    # Rebuild font cache
    fc-cache -f >/dev/null 2>&1 || true
    cecho "$C_GREEN" "[✓] Font cache rebuilt"

    cecho "$C_CYAN" "[*] Generating Polybar colors.ini..."
    mkdir -p "$POLYBAR_DIR"
    cat > "$POLYBAR_DIR/colors.ini" << 'EOF'
[colors]
background = #0b0d10
foreground = #d8b273
primary = #ffdd33
disabled = #6b7280
alert = #A54242
seg-1 = #2a303c
seg-2 = #272d37
seg-3 = #242a33
seg-4 = #20262e
seg-5 = #1d222a
seg-6 = #1a1f26
seg-7 = #171b21
seg-8 = #13161c
seg-9 = #0f1216
segment-active = #2a303c
EOF

    cecho "$C_CYAN" "[*] Generating Waybar style.css..."
    mkdir -p "$WAYBAR_DIR"
    cat > "$WAYBAR_DIR/style.css" << EOF
/* VVG ONLINE — Waybar (polybar parity: Terminal-Core)
   Palette per ~/.config/polybar/colors.ini:
   background #0b0d10, foreground #d8b273 (amber/tan mono text),
   primary #ffdd33, disabled #6b7280, alert #A54242, seg-1..seg-9 ramp.
   Contiguous dark segments, zero spacing, radius 0.
   Font: MesloLGL Nerd Font Mono (10pt ~ 13px). */
* {
    font-family: "IBM Plex Mono", "MesloLGL Nerd Font Mono", monospace;
    font-size: 13px;
    border-radius: 0px;
    min-height: 0;
}
window#waybar {
    background: #0b0d10;
    color: #d8b273;
    border-bottom: none;
}
#custom-launcher {
    background-color: #ffdd33;
    background-image: url("$HOME/.config/waybar/assets/logo.png");
    background-repeat: no-repeat;
    background-position: center;
    background-size: 22px;
    min-width: 32px;
    padding: 0;
}
#custom-launcher:hover {
    background-color: #e6c62e;
}
#workspaces {
    background: #0b0d10;
    padding: 0;
}
#workspaces button {
    padding: 0;
    min-width: 32px;
    color: #6b7280;
    background: transparent;
    border: none;
    border-bottom: 2px solid transparent;
}
#workspaces button.visible,
#workspaces button.occupied {
    color: #d8b273;
}
#workspaces button.active {
    color: #d8b273;
    background: #2a303c;
    border-bottom: 2px solid #ffdd33;
}
#workspaces button.urgent {
    color: #ffffff;
    background: #A54242;
}
#custom-weather { background: #2a303c; color: #d8b273; padding: 0 10px; }
#network { background: #272d37; color: #d8b273; padding: 0 10px; }
#network.disconnected { color: #6b7280; }
#cpu { background: #242a33; color: #d8b273; padding: 0 10px; }
#memory { background: #20262e; color: #d8b273; padding: 0 10px; }
#pulseaudio { background: #1d222a; color: #d8b273; padding: 0 10px; }
#pulseaudio.muted { color: #6b7280; }
#clock { background: #171b21; color: #d8b273; padding: 0 10px; }
#custom-clipboard { background: #13161c; color: #d8b273; padding: 0 10px; }
#custom-power { background: #0f1216; color: #d8b273; padding: 0 10px; }
#custom-power:hover { color: #ffdd33; }
EOF

    cecho "$C_GREEN" "[✓] VVG Design injection complete."
}

# ────────────────────────────────────────────────────────────────────────────
#  Stage 3: Configuration Deployment
# ────────────────────────────────────────────────────────────────────────────

stage_3_deploy() {
    header "Stage 3: Configuration Deployment"

    # Stage 3.1: Shortcut Translation
    cecho "$C_CYAN" "[*] Deploying i3 config..."
    mkdir -p "$HOME/.config/i3"
    cat > "$I3_CONFIG" << 'EOF'
# VVG ONLINE i3 Config
set $mod Mod4
font pango:IBM Plex Mono 9

# Terminal
bindsym $mod+Return exec alacritty

# Kill window
bindsym $mod+q kill

# Clipboard (xfce4-clipman popup — correct binary name is xfce4-popup-clipman)
bindsym $mod+c exec --no-startup-id xfce4-popup-clipman

# Launcher (strict-ASCII: -no-show-icons; combi syntax per rofi man page)
bindsym ctrl+space exec --no-startup-id rofi -show combi -combi-modi "drun,window,run" -modi combi -no-show-icons

# Focus
bindsym $mod+a focus left
bindsym $mod+s focus down
bindsym $mod+w focus up
bindsym $mod+d focus right

# Split
bindsym $mod+h split h
bindsym $mod+v split v
bindsym $mod+t split toggle

# Fullscreen
bindsym $mod+f fullscreen toggle

# Layout
bindsym $mod+r layout stacking
bindsym $mod+tab layout tabbed
bindsym $mod+e layout toggle split

# Workspaces
bindsym $mod+1 workspace number 1
bindsym $mod+2 workspace number 2
bindsym $mod+3 workspace number 3
bindsym $mod+4 workspace number 4
bindsym $mod+5 workspace number 5
bindsym $mod+6 workspace number 6
bindsym $mod+7 workspace number 7
bindsym $mod+8 workspace number 8
bindsym $mod+9 workspace number 9
bindsym $mod+0 workspace number 10

# Move to workspace
bindsym $mod+Shift+1 move container to workspace number 1
bindsym $mod+Shift+2 move container to workspace number 2
bindsym $mod+Shift+3 move container to workspace number 3
bindsym $mod+Shift+4 move container to workspace number 4
bindsym $mod+Shift+5 move container to workspace number 5
bindsym $mod+Shift+6 move container to workspace number 6
bindsym $mod+Shift+7 move container to workspace number 7
bindsym $mod+Shift+8 move container to workspace number 8
bindsym $mod+Shift+9 move container to workspace number 9
bindsym $mod+Shift+0 move container to workspace number 10

# Reload
bindsym $mod+Shift+c reload

# Floating
bindsym $mod+Shift+space floating toggle

# Borders
hide_edge_borders both
for_window [class=".*"] border pixel 1

# Display management (xrandr)
# Detect and configure displays on startup
exec --no-startup-id ~/.config/i3/display-setup.sh

# Autostart
exec_always --no-startup-id xsettingsd
exec_always --no-startup-id ~/.config/polybar/launch.sh
exec_always --no-startup-id xfce4-clipman
exec --no-startup-id picom -b
exec --no-startup-id dunst
EOF

    cecho "$C_CYAN" "[*] Deploying Sway config..."
    mkdir -p "$HOME/.config/sway"
    cat > "$SWAY_CONFIG" << 'EOF'
# VVG ONLINE Sway Config
set $mod Mod4
font pango:IBM Plex Mono 9

# Terminal
bindsym $mod+Return exec alacritty

# Kill window
bindsym $mod+q kill

# Clipboard: wl-clipboard provides wl-copy/wl-paste. History is kept by
# clipboard-history.sh via a wl-paste --watch daemon (see autostart below).
bindsym $mod+c exec --no-startup-id ~/.config/sway/clipboard-history.sh pick

# Launcher (strict-ASCII; Debian's rofi is X11-only, so it runs via XWayland)
bindsym ctrl+space exec --no-startup-id rofi -show combi -combi-modi "drun,window,run" -modi combi -no-show-icons

# Focus
bindsym $mod+a focus left
bindsym $mod+s focus down
bindsym $mod+w focus up
bindsym $mod+d focus right

# Split
bindsym $mod+h split h
bindsym $mod+v split v
bindsym $mod+t split toggle

# Fullscreen
bindsym $mod+f fullscreen toggle

# Layout
bindsym $mod+r layout stacking
bindsym $mod+tab layout tabbed
bindsym $mod+e layout toggle split

# Workspaces
bindsym $mod+1 workspace number 1
bindsym $mod+2 workspace number 2
bindsym $mod+3 workspace number 3
bindsym $mod+4 workspace number 4
bindsym $mod+5 workspace number 5
bindsym $mod+6 workspace number 6
bindsym $mod+7 workspace number 7
bindsym $mod+8 workspace number 8
bindsym $mod+9 workspace number 9
bindsym $mod+0 workspace number 10

# Move to workspace
bindsym $mod+Shift+1 move container to workspace number 1
bindsym $mod+Shift+2 move container to workspace number 2
bindsym $mod+Shift+3 move container to workspace number 3
bindsym $mod+Shift+4 move container to workspace number 4
bindsym $mod+Shift+5 move container to workspace number 5
bindsym $mod+Shift+6 move container to workspace number 6
bindsym $mod+Shift+7 move container to workspace number 7
bindsym $mod+Shift+8 move container to workspace number 8
bindsym $mod+Shift+9 move container to workspace number 9
bindsym $mod+Shift+0 move container to workspace number 10

# Reload
bindsym $mod+Shift+c reload

# Floating
bindsym $mod+Shift+space floating toggle

# Borders
hide_edge_borders both
for_window [class=".*"] border pixel 1

# Display management (swaymsg output)
# Detect and configure displays on startup
exec --no-startup-id ~/.config/sway/display-setup.sh

# Autostart
exec --no-startup-id waybar
exec --no-startup-id dunst
# Clipboard history daemon (wl-paste --watch feeds clipboard-history.sh)
exec --no-startup-id sh -c 'wl-paste --watch $HOME/.config/sway/clipboard-history.sh watch'
EOF

    cecho "$C_CYAN" "[*] Deploying Polybar config..."
    mkdir -p "$POLYBAR_DIR"
    cat > "$POLYBAR_DIR/config.ini" << 'EOF'
include-file = colors.ini

[bar/top]
width = 100%
height = 24pt
radius = 0
background = ${colors.background}
foreground = ${colors.foreground}
line-size = 3pt
border-size = 0
padding-left = 0
padding-right = 0
module-margin = 0
separator =
font-0 = "IBM Plex Mono:size=10;2"
modules-left = xworkspaces
modules-right = cpu memory network clock clipboard power
cursor-click = pointer
cursor-scroll = ns-resize
enable-ipc = true
wm-restack = i3

[module/xworkspaces]
type = internal/xworkspaces
label-active = [ %name% ]
label-active-background = ${colors.segment-active}
label-active-foreground = ${colors.primary}
label-occupied = %name%
label-occupied-padding = 1
label-empty = %name%
label-empty-padding = 1

[module/cpu]
type = internal/cpu
interval = 5
format-prefix = "[CPU] "
format-foreground = ${colors.foreground}
label = %percentage%%

[module/memory]
type = internal/memory
interval = 5
format-prefix = "[MEM] "
format-foreground = ${colors.foreground}
label = %percentage_used%%

[module/network]
type = internal/network
interval = 5
interface-type = wired
format-connected-prefix = "[NET] "
format-connected-foreground = ${colors.foreground}
label-connected = %local_ip%
format-disconnected-prefix = "[NET] "
format-disconnected-foreground = ${colors.disabled}
label-disconnected = offline

[module/clock]
type = internal/date
interval = 1
date = %H:%M:%S
label = [ %date% ]
label-foreground = ${colors.foreground}

[module/clipboard]
type = custom/script
exec = xclip -selection clipboard -o 2>/dev/null | head -c 30 | tr "\\n" " "
interval = 5
format-prefix = "[CB] "
format-foreground = ${colors.foreground}
click-left = xfce4-popup-clipman &

[module/power]
type = custom/text
label = "[PWR]"
label-foreground = ${colors.alert}
click-left = ~/.config/i3/power-menu.sh &
EOF

    # Polybar launch script
    cecho "$C_CYAN" "[*] Deploying Polybar launch script..."
    cat > "$POLYBAR_DIR/launch.sh" << 'EOF'
#!/usr/bin/env bash
# Polybar launch script — kills existing instances then starts fresh
pkill -x polybar 2>/dev/null || true
sleep 1
# Start polybar on the primary monitor
MONITOR=$(xrandr --query | grep " connected" | head -1 | awk '{print $1}')
if [[ -n "$MONITOR" ]]; then
    polybar -c "$HOME/.config/polybar/config.ini" top -m "$MONITOR" 2>&1 | tee /tmp/polybar.log &
else
    polybar -c "$HOME/.config/polybar/config.ini" top 2>&1 | tee /tmp/polybar.log &
fi
EOF
    chmod +x "$POLYBAR_DIR/launch.sh"

    # Power menu script for i3
    cecho "$C_CYAN" "[*] Deploying power menu script..."
    cat > "$HOME/.config/i3/power-menu.sh" << 'EOF'
#!/usr/bin/env bash
# Simple power menu for i3
rofi -dmenu -p "Power: " -lines 4 <<< "Shutdown
Reboot
Lock
Logout" | while read -r choice; do
    case "$choice" in
        Shutdown) systemctl poweroff ;;
        Reboot)   systemctl reboot ;;
        Lock)     i3lock ;;
        Logout)   i3-msg exit ;;
    esac
done
EOF
    chmod +x "$HOME/.config/i3/power-menu.sh"

    # Picom config (compositor for i3/X11)
    cecho "$C_CYAN" "[*] Deploying picom config..."
    mkdir -p "$HOME/.config/picom"
    cat > "$HOME/.config/picom/picom.conf" << 'EOF'
# VVG ONLINE picom config — glassmorphism + zero-radius
# Strict-ASCII, rgba() tokens, 0px corners

# Shadows
shadow = true;
shadow-radius = 4;
shadow-opacity = 0.15;
shadow-color = "#000000";
shadow-exclude = [
    "class_g = 'Alacritty'",
    "class_g = 'Rofi'",
    "class_g = 'Polybar'",
    "class_g = 'Waybar'"
];

# Transparency
alpha-step = 0.01;

# Glassmorphism blur (picom option is blur-method — not "blur: method")
blur-method = "dual_kawase";
blur-strength = 14;
blur-background-frame = false;

# Corners: picom draws square corners by default (0px), satisfying the VVG
# strict-zero-radius requirement. (picom 12+ also has corner-radius; not
# needed on older builds such as bookworm's 9.1.)

# Window type rules
wintypes: {
    tooltip = { fade = true; shadow = false; };
    dropdown_menu = { opacity = 1.0; };
    popup_menu = { opacity = 1.0; };
};

# Fading
fading = true;
fade-delta = 3;
fade-exclude = [];

# Backend
backend = "glx";
glx-no-stencil = true;
glx-no-reuse-pixmap = true;

# Sync to VSync
vsync = true;

# Mark focused windows
mark-wmwin-focused = true;
mark-ovredir-focused = true;
EOF

    # xsettingsd config (used by the i3 autostart entry)
    cecho "$C_CYAN" "[*] Deploying xsettingsd config..."
    mkdir -p "$HOME/.config/xsettingsd"
    cat > "$HOME/.config/xsettingsd/xsettingsd" << 'EOF'
Gtk/ThemeName = "Adwaita"
Net/IconThemeName = "Adwaita"
Gtk/CursorThemeName = "Adwaita"
Xft/Antialias = 1
Xft/Hinting = 1
Xft/HintStyle = "hintslight"
Xft/RGBA = "rgb"
EOF

    # Display setup script for i3 (xrandr)
    cecho "$C_CYAN" "[*] Deploying i3 display setup script..."
    mkdir -p "$HOME/.config/i3"
    cat > "$HOME/.config/i3/display-setup.sh" << 'SCRIPT'
#!/usr/bin/env bash
# Display setup for i3 — enable all connected outputs at their preferred
# (native) mode. No hardcoded resolutions. The laptop panel (if present)
# becomes primary; externals chain to its right via --right-of.

connected=$(xrandr --query | awk '/ connected/ {print $1}')
if [[ -z "$connected" ]]; then
    exit 0
fi

primary=""
externals=()
for out in $connected; do
    case "$out" in
        eDP*|LVDS*|DSI*) primary="$out" ;;
        *)               externals+=("$out") ;;
    esac
done
# Fallback: first connected output becomes primary
[[ -z "$primary" ]] && primary=$(echo "$connected" | head -1)

for out in $connected; do
    xrandr --output "$out" --auto
done
xrandr --output "$primary" --primary

prev="$primary"
for out in "${externals[@]}"; do
    xrandr --output "$out" --auto --right-of "$prev"
    prev="$out"
done
SCRIPT
    chmod +x "$HOME/.config/i3/display-setup.sh"

    # Display setup script for Sway (swaymsg)
    cecho "$C_CYAN" "[*] Deploying Sway display setup script..."
    mkdir -p "$HOME/.config/sway"
    cat > "$HOME/.config/sway/display-setup.sh" << 'SCRIPT'
#!/usr/bin/env bash
# Display setup for Sway — ensure connected outputs are enabled.
# Sway already picks each output's preferred mode; no hardcoded resolutions.
# Layout: laptop panel at the origin, externals stacked to its right.

outputs=$(swaymsg -t get_outputs | jq -r '.[] | select(.active) | .name')
if [[ -z "$outputs" ]]; then
    exit 0
fi

for out in $outputs; do
    swaymsg output "$out" enable 2>/dev/null || true
done

primary=$(echo "$outputs" | grep -E '^(eDP|LVDS|DSI)' | head -1)
[[ -z "$primary" ]] && primary=$(echo "$outputs" | head -1)

# Position: primary at origin, externals stacked to the right
x=0
while read -r out; do
    if [[ "$out" == "$primary" ]]; then
        swaymsg output "$out" position 0 0
    else
        swaymsg output "$out" position "$x" 0
        w=$(swaymsg -t get_outputs | jq -r --arg n "$out" '.[] | select(.name == $n) | .rect.width // 0')
        x=$((x + ${w:-0}))
    fi
done <<< "$outputs"
SCRIPT
    chmod +x "$HOME/.config/sway/display-setup.sh"

    # Clipboard history helper for Sway (wl-clipboard + rofi only; no extra daemon)
    cecho "$C_CYAN" "[*] Deploying Sway clipboard history helper..."
    cat > "$HOME/.config/sway/clipboard-history.sh" << 'EOF'
#!/usr/bin/env bash
# VVG clipboard history for Sway — wl-clipboard + rofi only.
#   watch : append the new selection (stdin) to the history file
#   pick  : rofi picker over history; copies the choice back to the clipboard
# Note: entries are line-based; internal newlines collapse to spaces.
HIST="$HOME/.cache/vvg/clip-history"

case "${1:-pick}" in
    watch)
        mkdir -p "$(dirname "$HIST")"
        text="$(cat)"
        [ -z "$text" ] && exit 0
        # collapse newlines/tabs so each entry stays on one line
        text="$(printf '%s' "$text" | tr '\n\t' '  ')"
        [ "$(tail -n 1 "$HIST" 2>/dev/null)" = "$text" ] && exit 0
        printf '%s\n' "$text" >> "$HIST"
        tail -n 100 "$HIST" > "$HIST.tmp" && mv "$HIST.tmp" "$HIST"
        ;;
    pick)
        [ -f "$HIST" ] || exit 0
        sel="$(tac "$HIST" | awk '!seen[$0]++' | rofi -dmenu -i -p "clipboard" -no-show-icons)" || exit 0
        [ -z "$sel" ] && exit 0
        printf '%s' "$sel" | wl-copy
        ;;
esac
EOF
    chmod +x "$HOME/.config/sway/clipboard-history.sh"

    cecho "$C_CYAN" "[*] Deploying Waybar config..."
    mkdir -p "$WAYBAR_DIR"
    # waybar 0.9.x (Debian 12) reads ONLY 'config' — 'config.jsonc' is ignored.
    # Polybar-parity rice: near-black bar, amber mono text, contiguous
    # seg-1..seg-9 ramp (see ~/.config/polybar/colors.ini), MesloLGL Nerd
    # Font Mono, radius 0. Logo chip left; weather/net/cpu/mem/audio/clock/
    # clipboard/power segments right. Needs MesloLGL Nerd Font Mono installed.
    cat > "$WAYBAR_DIR/config" << 'EOF'
{
    "layer": "top",
    "position": "top",
    "height": 32,
    "spacing": 0,
    "modules-left": [
        "custom/launcher",
        "sway/workspaces"
    ],
    "modules-right": [
        "custom/weather",
        "network",
        "cpu",
        "memory",
        "pulseaudio",
        "clock",
        "custom/clipboard",
        "custom/power"
    ],
    "custom/launcher": {
        "format": " ",
        "on-click": "rofi -show combi -combi-modi 'drun,window,run' -modi combi -show-icons",
        "on-click-right": "~/.config/sway/clipboard-history.sh pick",
        "tooltip": false
    },
    "sway/workspaces": {
        "format": "{name}",
        "format-icons": {
            "1": "1",
            "2": "2",
            "3": "3",
            "4": "4",
            "5": "5",
            "6": "6",
            "7": "7",
            "8": "8",
            "9": "9",
            "10": "10"
        },
        "on-click": "activate",
        "sort-by-number": true,
        "show-empty": true,
        "persistent-workspaces": {}
    },
    "custom/weather": {
        "exec": "$HOME/.config/polybar/weather.sh",
        "interval": 60,
        "on-click": "xdg-open https://wttr.in",
        "tooltip": false
    },
    "network": {
        "format-wifi": "⇡ {bandwidthDownBits} ⇣ {bandwidthUpBits}",
        "format-ethernet": "⇡ {bandwidthDownBits} ⇣ {bandwidthUpBits}",
        "format-linked": "󰈁 {ifname}",
        "format-disconnected": "󰖂 offline",
        "interval": 2
    },
    "cpu": {
        "format": "󰔛 {usage}%",
        "interval": 2
    },
    "memory": {
        "format": "󰍛 {percentage}% {used:0.1f}G",
        "interval": 2
    },
    "pulseaudio": {
        "format": "{icon} {volume}%",
        "format-muted": "󰖁 muted",
        "format-icons": {
            "default": ["󰕾", "", "󰕾"]
        },
        "on-click": "pamixer -t",
        "scroll-step": 5
    },
    "clock": {
        "format": "{:%d-%m-%Y  %H:%M:%S}",
        "tooltip": true,
        "tooltip-format": "<big>{:%Y-%m-%d}</big>\n<tt><small>{calendar}</small></tt>"
    },
    "custom/clipboard": {
        "exec": "$HOME/.config/polybar/clipboard-preview.sh",
        "interval": 5,
        "on-click": "~/.config/sway/clipboard-history.sh pick",
        "tooltip": false
    },
    "custom/power": {
        "format": " ⏻ ",
        "on-click": "swaynag -t warning -m 'Power menu?' -B 'Reboot' 'systemctl reboot' -B 'Shutdown' 'systemctl poweroff' -s 'Cancel'",
        "tooltip": false
    }
}
EOF
    # VVG logo chip asset (best-effort): render the brand SVG when tooling
    # and the assets repo are present; bar degrades gracefully without it.
    mkdir -p "$WAYBAR_DIR/assets"
    if [ ! -f "$WAYBAR_DIR/assets/logo.png" ]; then
        LOGO_SVG="$HOME/_public/_vvg-online/_internal/_assets/_images/_logo/logo-2025.svg"
        if [ -f "$LOGO_SVG" ] && command -v inkscape >/dev/null 2>&1; then
            inkscape "$LOGO_SVG" -w 44 -h 44 -o "$WAYBAR_DIR/assets/logo.png" >/dev/null 2>&1 || true
        fi
    fi

    cecho "$C_CYAN" "[*] Deploying Rofi config..."
    mkdir -p "$ROFI_DIR"
    cat > "$ROFI_DIR/config.rasi" << 'EOF'
@theme "/usr/share/rofi/themes/solarized.rasi"
EOF

    cecho "$C_GREEN" "[✓] Configuration deployment complete."
}

# ────────────────────────────────────────────────────────────────────────────
#  Stage 4: Session Registration
# ────────────────────────────────────────────────────────────────────────────

stage_4_register() {
    header "Stage 4: Session Registration"

    cecho "$C_CYAN" "[*] Creating i3 session file..."
    sudo_run mkdir -p /usr/share/xsessions
    cat > /tmp/i3.desktop << 'EOF'
[Desktop Entry]
Name=i3
Comment=improved dynamic tiling window manager
Exec=i3
TryExec=i3
Type=Application
X-LightDM-DesktopName=i3
DesktopNames=i3
Keywords=tiling;wm;windowmanager;window;manager;
EOF
    sudo_run cp /tmp/i3.desktop /usr/share/xsessions/i3.desktop
    rm -f /tmp/i3.desktop

    cecho "$C_CYAN" "[*] Creating Sway session file..."
    sudo_run mkdir -p /usr/share/wayland-sessions
    cat > /tmp/sway.desktop << 'EOF'
[Desktop Entry]
Name=Sway
Comment=An i3-compatible Wayland compositor
Exec=sway
Type=Application
EOF
    sudo_run cp /tmp/sway.desktop /usr/share/wayland-sessions/sway.desktop
    rm -f /tmp/sway.desktop

    cecho "$C_GREEN" "[✓] Session registration complete."
}

# ────────────────────────────────────────────────────────────────────────────
#  Stage 5: Verification & Cleanup
# ────────────────────────────────────────────────────────────────────────────

stage_5_verify() {
    header "Stage 5: Verification & Cleanup"

    cecho "$C_CYAN" "[*] Running audit..."
    # Single source of truth: audit exactly what Stage 1 installed.
    # shellcheck disable=SC2086
    for pkg in $PKGS; do
        if pkg_installed "$pkg"; then
            cecho "$C_GREEN" "[✓] $pkg installed"
        else
            cecho "$C_RED" "[✗] $pkg missing"
        fi
    done

    # Font presence check (font_present — fc-list based; fc-cache prints no names)
    for fam in "IBM Plex Mono" "IBM Plex Sans"; do
        if font_present "$fam"; then
            cecho "$C_GREEN" "[✓] font: $fam"
        else
            cecho "$C_YELLOW" "[!] font missing: $fam (re-run Stage 2 or install distro package)"
        fi
    done

    cecho "$C_GREEN" "[✓] Verification complete."
}

# ────────────────────────────────────────────────────────────────────────────
#  Main Menu
# ────────────────────────────────────────────────────────────────────────────

print_banner() {
    printf "${C_YELLOW}"
    cat << 'EOF'
╔══════════════════════════════════════════════════╗
║                                                  ║
║     VVG ONLINE  //  DUAL-ENVIRONMENT ORCHESTRATOR ║
║     // ACCESS THE FUTURE                         ║
║                                                  ║
╚══════════════════════════════════════════════════╝
EOF
    printf "${C_RESET}\n"
}

main() {
    print_banner

    # Handle --remove flag
    if [[ "${1:-}" == "--remove" ]]; then
        header "Removing VVG Desktop Setup"
        local backup_dir="$HOME/.config/vvg-backups"
        if [[ -d "$backup_dir" ]]; then
            local latest_backup
            latest_backup=$(ls -td "$backup_dir"/*/ 2>/dev/null | head -1)
            if [[ -n "$latest_backup" ]]; then
                cecho "$C_CYAN" "[*] Restoring from latest backup: $latest_backup"
                for dir in i3 sway polybar waybar rofi alacritty; do
                    if [[ -d "$latest_backup/$dir" ]]; then
                        rm -rf "$HOME/.config/$dir"
                        cp -r "$latest_backup/$dir" "$HOME/.config/$dir"
                        cecho "$C_GREEN" "[✓] Restored ~/.config/$dir"
                    fi
                done
            fi
        fi
        # Remove session files
        sudo_run rm -f /usr/share/xsessions/i3.desktop
        sudo_run rm -f /usr/share/wayland-sessions/sway.desktop
        cecho "$C_GREEN" "[✓] Session files removed"
        # Remove installed packages (apt purge / dnf remove — the valid forms;
        # 'apt install --purge' does not exist)
        cecho "$C_CYAN" "[*] Removing installed packages..."
        if [[ "$PKG_MGR" == "apt" ]]; then
            # shellcheck disable=SC2086
            sudo_run apt purge -y $PKGS || true
        else
            # shellcheck disable=SC2086
            sudo_run dnf remove -y $PKGS || true
        fi
        cecho "$C_GREEN" "[✓] Packages removed. Restore from backup if needed."
        exit 0
    fi

    echo ""
    echo "  1) Run full setup (Stages 0-5)"
    echo "  2) Run Stage 0 only (Pre-flight Audit)"
    echo "  3) Run Stage 1 only (Core Engine Installation)"
    echo "  4) Run Stage 2 only (VVG Design Injection)"
    echo "  5) Run Stage 3 only (Configuration Deployment)"
    echo "  6) Run Stage 4 only (Session Registration)"
    echo "  7) Run Stage 5 only (Verification & Cleanup)"
    echo "  8) Exit"
    echo ""
    read -r -p "Select an option: " choice || exit 0

    case "$choice" in
        1)
            stage_0_preflight
            stage_1_install
            stage_2_design
            stage_3_deploy
            stage_4_register
            stage_5_verify
            ;;
        2) stage_0_preflight ;;
        3) stage_1_install ;;
        4) stage_2_design ;;
        5) stage_3_deploy ;;
        6) stage_4_register ;;
        7) stage_5_verify ;;
        8) exit 0 ;;
        *) echo "Invalid option" ;;
    esac
}

main "$@"
