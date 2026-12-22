#!/usr/bin/env bash
# ============================================================================
#  VVG ONLINE  //  i3WM SETUP UTILITY
#  // ACCESS THE FUTURE
#
#  Interactive menu-driven tool to install and configure i3wm on
#  Debian/Ubuntu Linux without a full desktop environment.
#
#  Usage:  bash _i3wm-setup-utility.sh [--check|--all|--nosteam]
#
#  Stages:
#    Stage 1: Essential            — apps needed right after a fresh OS install
#                                    (nano, timeshift, fresh, superfile, fastfetch,
#                                    btop, NVIDIA drivers, network & firewall)
#    Stage 2: i3 Setup             — i3wm without DE, dark theme, polybar, fonts,
#                                    clipboard manager, flatpak integration
#    Stage 3: Flatpak + Browsers   — Zen, Edge, OBS Studio
#    Stage 4: Coding + Productivity— editors, design tools, runtimes, media
#    Stage 5: Containers           — Podman, Docker, self-hosted apps
#    Stage 6: Local LLM            — llama.cpp, vLLM, ComfyUI, Hermes
#    Stage 7: Gaming               — Steam
#    Stage 10: Penpot              — Design Tool (multi-container via podman-compose)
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

POWERLINE_TAG='\ue0b0'

# ────────────────────────────────────────────────────────────────────────────
#  Paths
# ────────────────────────────────────────────────────────────────────────────

I3_CONFIG="$HOME/.config/i3/config"
POLYBAR_DIR="$HOME/.config/polybar"
GTK3_DIR="$HOME/.config/gtk-3.0"
GTK4_DIR="$HOME/.config/gtk-4.0"
XSETTINGSD_DIR="$HOME/.config/xsettingsd"
FONTS_DIR="$HOME/.local/share/fonts/jetbrains-mono"

# ────────────────────────────────────────────────────────────────────────────
#  Log file setup
# ────────────────────────────────────────────────────────────────────────────

LOG_UUID="$(uuidgen 2>/dev/null || cat /proc/sys/kernel/random/uuid 2>/dev/null || date +%s)"
LOG_FILE="$HOME/_public/_logs/_i3wm-install-script-log-${LOG_UUID}.txt"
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

flatpak_app_installed() {
    flatpak list --app --columns=application 2>/dev/null | grep -qxF "$1"
}

svc_active() {
    systemctl is-active --quiet "$1" 2>/dev/null
}

file_exists() {
    [[ -f "$1" ]]
}

dir_has_files() {
    [[ -d "$1" ]] && [[ -n "$(ls -A "$1" 2>/dev/null)" ]]
}

podman_container_running() {
    command -v podman &>/dev/null && podman ps --format "{{.Names}}" 2>/dev/null | grep -qxF "$1"
}

command_exists() {
    command -v "$1" &>/dev/null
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

# ── Firewall port helper (LAN-exposed by default) ──
firewalld_open_port() {
    local port="$1"
    local proto="${2:-tcp}"
    cecho "$C_CYAN" "  [*] Opening port $port/$proto in firewalld..."
    sudo_run firewall-cmd --permanent --zone=public --add-port="${port}/${proto}" 2>/dev/null || true
}
firewalld_apply() {
    sudo_run firewall-cmd --reload 2>/dev/null || true
}

# ────────────────────────────────────────────────────────────────────────────
#  Distribution Detection & Package Management
# ────────────────────────────────────────────────────────────────────────────

# Detect distribution and set package manager variables
detect_distro() {
    if [[ -f /etc/os-release ]]; then
        # shellcheck source=/dev/null
        . /etc/os-release
        DISTRO_ID="$ID"
        DISTRO_LIKE="${ID_LIKE:-}"
        DISTRO_VERSION_ID="${VERSION_ID:-}"
    else
        cecho "$C_RED" "[!] Cannot detect distribution — /etc/os-release missing"
        exit 1
    fi

    case "$DISTRO_ID" in
        debian|ubuntu)
            PKG_MGR="apt"
            PKG_CHECK_CMD="dpkg -l"
            INSTALL_CMD="apt install --no-install-recommends -y"
            UPDATE_CMD="apt update"
            UPGRADE_CMD="apt upgrade -y"
    # Debian/Ubuntu package names
    I3_PKGS="i3-wm i3status i3lock suckless-tools"
    XORG_PKGS="xorg xinit xserver-xorg-video-all"
    FONT_PKGS="fonts-dejavu-core fonts-dejavu-extra fonts-noto-core fonts-roboto-fontface fonts-ubuntu fonts-ebgaramond fonts-ibm-plex fonts-ibm-plex-mono fonts-ibm-plex-sans"
    THEME_PKGS="orchis-gtk-theme papirus-icon-theme"
    QT_PKGS="qt5-gtk-platformtheme qt6-gtk-platformtheme kde-config-gtk-style qt5ct qt6ct"
    ESSENTIAL_PKGS="nano timeshift btop"
    I3_TOOL_PKGS="alacritty network-manager-gnome pavucontrol polybar rofi xfce4-screenshooter xsettingsd feh yt-dlp flatpak xdotool"
    CLIPBOARD_PKG="xfce4-clipman"
    KDECONNECT_PKG="kdeconnect"
    STEAM_PKGS="steam"
    DESIGN_PKGS="inkscape gimp krita darktable scribus audacity kdenlive"
    DOCKER_PKGS="docker.io"
    CONTAINER_PKGS="podman podman-compose uidmap distrobox"
    PROD_PKGS="libreoffice dolphin gnome-calculator gnome-calendar"
    MEDIA_PKGS="vlc libavcodec-extra gstreamer1.0-plugins-good gstreamer1.0-plugins-bad gstreamer1.0-plugins-ugly"
    FIREWALL_PKGS="firewalld"
    XRDP_PKGS="xrdp"
    LLM_BUILD_PKGS="cmake build-essential"
    # Steam 32-bit
    STEAM_I386_PKGS="libnvidia-gl-*:i386 libnvidia-decode-*:i386 libnvidia-encode-*:i386 libnvidia-compute-*:i386"
    ;;
    fedora)
    PKG_MGR="dnf"
    PKG_CHECK_CMD="rpm -q"
    INSTALL_CMD="dnf install -y"
    UPDATE_CMD="dnf check-update"
    UPGRADE_CMD="dnf upgrade -y"
    # Fedora package names
    I3_PKGS="i3 i3status i3lock dmenu"
    XORG_PKGS="xorg-x11-server-Xorg xorg-x11-xinit xorg-x11-drv-*"
    FONT_PKGS="dejavu-fonts-all google-noto-fonts-all google-roboto-fonts eb-garamond-fonts ibm-plex-fonts ibm-plex-mono-fonts ibm-plex-sans-fonts"
    THEME_PKGS="materia-gtk-theme papirus-icon-theme"
    QT_PKGS="qt5-qtstyleplugins qt6-qtstyleplugins"
    ESSENTIAL_PKGS="nano timeshift btop"
    I3_TOOL_PKGS="alacritty NetworkManager-gnome pavucontrol polybar rofi xfce4-screenshooter xsettingsd feh yt-dlp flatpak xdotool"
    CLIPBOARD_PKG="xfce4-clipman-plugin"
    KDECONNECT_PKG="kde-connect"
    STEAM_PKGS="steam"
    DESIGN_PKGS="inkscape gimp krita darktable scribus audacity kdenlive"
    DOCKER_PKGS="docker"
    CONTAINER_PKGS="podman podman-compose uidmap distrobox"
    PROD_PKGS="libreoffice dolphin gnome-calculator gnome-calendar"
    MEDIA_PKGS="vlc libavcodec-freeworld gstreamer1-plugins-good gstreamer1-plugins-bad gstreamer1-plugins-ugly-free"
    FIREWALL_PKGS="firewalld"
    XRDP_PKGS="xrdp"
    LLM_BUILD_PKGS="cmake gcc gcc-c++ make"
    # Steam 32-bit handled via dnf multilib
    STEAM_I386_PKGS=""
    ;;
    *)
    cecho "$C_RED" "[!] Unsupported distribution: $DISTRO_ID"
    cecho "$C_YELLOW" "    Supported: debian, ubuntu, fedora"
    exit 1
    ;;
  esac


    # VSCode Insiders: snap on Ubuntu, dnf on Fedora
    if [[ "$DISTRO_ID" == "ubuntu" ]]; then
        VSCODE_INSTALL="sudo snap install code-insiders --classic"
    elif [[ "$DISTRO_ID" == "fedora" ]]; then
        VSCODE_INSTALL="dnf install -y code-insiders"
    else
        # Debian: use snap or skip
        VSCODE_INSTALL="sudo snap install code-insiders --classic"
    fi

    # Zed install is same across all (curl script)
    ZED_INSTALL="curl -f https://zed.dev/install.sh | sh"

    # opencode install is same across all
    OPENCODE_INSTALL="curl -fsSL https://opencode.ai/install.sh | sh"

    # Docker post-install service name
    DOCKER_SERVICE="docker"
}

# Initialize distro detection
detect_distro

# Package installed check — works for both apt and dnf
pkg_installed() {
    case "$PKG_MGR" in
        apt) dpkg -l "$1" 2>/dev/null | grep -q '^ii' ;;
        dnf) rpm -q "$1" &>/dev/null ;;
    esac
}

# Update package cache
update_pkg_cache() {
    case "$PKG_MGR" in
        apt) sudo_run apt update ;;
        dnf) sudo_run dnf check-update || true ;;
    esac
}

# Install packages with distro-appropriate flags
pkg_install() {
    case "$PKG_MGR" in
        apt) sudo_run apt install --no-install-recommends -y "$@" ;;
        dnf) sudo_run dnf install -y "$@" ;;
    esac
}

# ────────────────────────────────────────────────────────────────────────────
#  Helpers — Dynamic Interface Detection
# ────────────────────────────────────────────────────────────────────────────

detect_wireless_interface() {
    # Find the first wireless interface that is UP
    local iface
    iface=$(ip -o link show type wireless 2>/dev/null | awk -F': ' '/state UP/ {print $2; exit}')
    if [[ -z "$iface" ]]; then
        iface=$(ip -o link show type wireless 2>/dev/null | awk -F': ' '{print $2; exit}')
    fi
    echo "$iface"
}

detect_ethernet_interface() {
    # Find the first ethernet interface that is UP
    local iface
    iface=$(ip -o link show type ether 2>/dev/null | awk -F': ' '/state UP/ {print $2; exit}')
    if [[ -z "$iface" ]]; then
        iface=$(ip -o link show type ether 2>/dev/null | awk -F': ' '{print $2; exit}')
    fi
    echo "$iface"
}

detect_displays() {
    # Detect connected displays and their preferred modes
    # Output format: NAME:MODE:RATE:POS_X:POS_Y (one per line)
    xrandr --query 2>/dev/null | grep -E '^[A-Z][A-Z0-9-]+ connected' | while read -r line; do
        local name
        name=$(echo "$line" | awk '{print $1}')
        local preferred_mode
        preferred_mode=$(echo "$line" | grep -oP '\d+x\d+\+\d+\+\d+(?= \(preferred\))' || echo "$line" | grep -oP '\d+x\d+\+\d+\+\d+' | head -1)
        local rate
        rate=$(echo "$line" | grep -oP '\d+Hz' | head -1 || echo "60")
        echo "${name}:${preferred_mode}:${rate}"
    done
}

# ────────────────────────────────────────────────────────────────────────────
#  NVIDIA Drivers (Stage 1)
# ────────────────────────────────────────────────────────────────────────────

install_nvidia_drivers() {
    header "NVIDIA Driver Installation"

    case "$DISTRO_ID" in
        ubuntu)
            cecho "$C_CYAN" "[*] Ubuntu: Using ubuntu-drivers install..."
            sudo_run ubuntu-drivers install
            ;;
        debian)
            cecho "$C_CYAN" "[*] Debian: Detecting NVIDIA hardware..."
            sudo_run apt install -y nvidia-detect
            cecho "$C_CYAN" "[*] nvidia-detect output:"
            nvidia-detect
            cecho "$C_YELLOW" "[!] Install the driver version shown above manually:"
            cecho "$C_YELLOW" "    sudo apt install nvidia-driver firmware-misc-nonfree"
            cecho "$C_YELLOW" "    Then REBOOT and run this phase again to verify."
            return 0
            ;;
        fedora)
            cecho "$C_CYAN" "[*] Fedora: Installing NVIDIA drivers via RPM Fusion..."
            # Check if RPM Fusion is enabled
            if ! dnf repolist enabled | grep -q rpmfusion; then
                cecho "$C_YELLOW" "[!] RPM Fusion not detected — enabling..."
                sudo_run dnf install -y \
                    https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm \
                    https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm
            fi
            sudo_run dnf install -y akmod-nvidia xorg-x11-drv-nvidia-cuda
            ;;
    esac

    # ── Verification ──
    echo ""
    cecho "$C_CYAN" "[*] Verifying NVIDIA driver installation..."

    if command_exists nvidia-smi; then
        cecho "$C_GREEN" "[✓] nvidia-smi found — running diagnostics..."
        nvidia-smi
        echo ""
        cecho "$C_GREEN" "[✓] NVIDIA driver is working correctly."
    else
        cecho "$C_YELLOW" "[!] nvidia-smi not found yet."
        cecho "$C_YELLOW" "    This is normal immediately after installation."
        cecho "$C_YELLOW" "    A REBOOT is required to load the kernel module."
        echo ""
        cecho "$C_CYAN" "    After reboot, verify with:"
        cecho "$C_CYAN" "      nvidia-smi"
    fi
}

# ────────────────────────────────────────────────────────────────────────────
#  Banner
# ────────────────────────────────────────────────────────────────────────────

print_banner() {
    printf "${C_YELLOW}"
    cat << 'EOF'
╔══════════════════════════════════════════════════╗
║                                                  ║
║     VVG ONLINE  //  i3WM SETUP UTILITY           ║
║     // ACCESS THE FUTURE                         ║
║                                                  ║
║     Automated i3 Window Manager Installer        ║
║     for Debian / Ubuntu / Fedora Linux           ║
║                                                  ║
╚══════════════════════════════════════════════════╝

 _ _____
(_)___ /_      ___ __ ___
| | |_ \ \ /\ / / '_ ` _ \
| |___) \ V  V /| | | | | |
|_|____/ \_/\_/ |_| |_| |_|

EOF
    printf "${C_RESET}\n"
}

# ────────────────────────────────────────────────────────────────────────────
#  Status / Audit (by stage)
# ────────────────────────────────────────────────────────────────────────────

check_status() {
    header "System Audit (${DISTRO_ID^})"

    # Stage 1 - Essential
    printf "  ${C_YELLOW}Stage 1 — Essential${C_RESET}\n"
    printf "  $(status_icon pkg_installed nano) nano\n"
    printf "  $(status_icon pkg_installed timeshift) timeshift\n"
    printf "  $(status_icon command_exists fresh) fresh\n"
    printf "  $(status_icon command_exists fastfetch) fastfetch\n"
    printf "  $(status_icon pkg_installed btop) btop\n"
    printf "  $(status_icon command_exists spf) superfile (spf)\n"
    printf "  $(status_icon command_exists nvidia-smi) NVIDIA drivers\n"
    for p in $FIREWALL_PKGS; do
        printf "  $(status_icon pkg_installed "$p") $p\n"
    done
    printf "  $(status_icon svc_active firewalld) firewalld (active)\n"
    printf "\n"

    # Stage 2 - i3 Setup
    printf "  ${C_YELLOW}Stage 2 — i3 Setup${C_RESET}\n"
    printf "  $(status_icon pkg_installed xorg) xorg\n"
    printf "  $(status_icon pkg_installed xinit) xinit\n"
    for p in $I3_PKGS; do
        printf "  $(status_icon pkg_installed "$p") $p\n"
    done
    printf "  $(status_icon file_exists ~/.xinitrc) ~/.xinitrc\n"
    printf "  $(status_icon pkg_installed xrdp) xrdp\n"
    printf "  $(status_icon file_exists ~/.xsession) ~/.xsession\n"
    printf "  $(status_icon dir_has_files "$POLYBAR_DIR") polybar config\n"
    printf "  $(status_icon pkg_installed rofi) rofi\n"
    printf "  $(status_icon pkg_installed "$CLIPBOARD_PKG") $CLIPBOARD_PKG\n"
    printf "  $(status_icon pkg_installed flatpak) flatpak\n"
    printf "  $(status_icon pkg_installed "$KDECONNECT_PKG") KDE Connect\n"
    printf "  $(status_icon file_exists ~/.opencode/bin/opencode) opencode CLI\n"
    printf "  $(status_icon command_exists copyparty) copyparty\n"
    printf "\n"

    # Stage 2 - Fonts & Theming
    printf "  ${C_YELLOW}Stage 2 — Fonts & Theming${C_RESET}\n"
    for p in $FONT_PKGS; do
        printf "  $(status_icon pkg_installed "$p") $p\n"
    done
    for p in $THEME_PKGS; do
        printf "  $(status_icon pkg_installed "$p") $p\n"
    done
    printf "  $(status_icon dir_has_files "$FONTS_DIR") JetBrains Mono\n"
    printf "  $(status_icon file_exists "$GTK3_DIR/settings.ini") GTK3 config\n"
    printf "  $(status_icon file_exists "$GTK4_DIR/settings.ini") GTK4 config\n"
    printf "  $(status_icon file_exists ~/.gtkrc-2.0) GTK2 config\n"
    printf "  $(status_icon pkg_installed xsettingsd) xsettingsd\n"
    printf "  $(status_icon file_exists "$XSETTINGSD_DIR/xsettingsd.conf") xsettingsd.conf\n"
    printf "\n"

    # Stage 3 - Flatpak + Browsers
    printf "  ${C_YELLOW}Stage 3 — Flatpak + Browsers${C_RESET}\n"
    printf "  $(status_icon flatpak_app_installed io.github.zen_browser.zen) Zen Browser\n"
    printf "  $(status_icon flatpak_app_installed com.microsoft.Edge) Microsoft Edge\n"
    printf "  $(status_icon flatpak_app_installed com.obsproject.Studio) OBS Studio\n"
    printf "\n"

    # Stage 4 - Coding + Productivity
    printf "  ${C_YELLOW}Stage 4 — Coding + Productivity${C_RESET}\n"
    printf "  $(status_icon command_exists code-insiders) VSCode Insiders\n"
    printf "  $(status_icon command_exists zed) Zed\n"
    for p in $DESIGN_PKGS; do
        printf "  $(status_icon pkg_installed "$p") $p\n"
    done
    printf "  $(status_icon flatpak_app_installed org.blender.Blender) Blender (flatpak)\n"
    printf "  $(status_icon file_exists "$HOME/.nvm/nvm.sh") nvm\n"
    printf "  $(status_icon command_exists dotnet) .NET SDK\n"
    printf "  $(status_icon test -d "$HOME/venvs") Python venvs\n"
    for p in $PROD_PKGS; do
        printf "  $(status_icon pkg_installed "$p") $p\n"
    done
    for p in $MEDIA_PKGS; do
        printf "  $(status_icon pkg_installed "$p") $p\n"
    done
    printf "  $(status_icon command_exists tixati) tixati\n"
    printf "\n"

    # Stage 5 - Containers
    printf "  ${C_YELLOW}Stage 5 — Containers${C_RESET}\n"
    printf "  $(status_icon command_exists podman) podman\n"
    printf "  $(status_icon command_exists podman-compose) podman-compose\n"
    printf "  $(status_icon pkg_installed docker.io || pkg_installed docker) docker\n"
    printf "  $(status_icon podman_container_running postgres) postgres (container)\n"
    printf "  $(status_icon podman_container_running mysql) mysql (container)\n"
    printf "  $(status_icon podman_container_running code-server) code-server (container)\n"
    printf "  $(status_icon podman_container_running jupyter) jupyter (container)\n"
    printf "  $(status_icon podman_container_running excalidraw) excalidraw (container)\n"
    printf "\n"

    # Stage 6 - Local LLM
    printf "  ${C_YELLOW}Stage 6 — Local LLM${C_RESET}\n"
    printf "  $(status_icon command_exists llama-cli || command_exists llama-server) llama.cpp\n"
    printf "  $(status_icon podman_container_running vllm) vLLM (container)\n"
    printf "  $(status_icon podman_container_running comfyui) ComfyUI (container)\n"
    printf "  $(status_icon podman_container_running hermes) Hermes Agent (container)\n"
    printf "\n"

    # Stage 7 - Gaming
    printf "  ${C_YELLOW}Stage 7 — Gaming${C_RESET}\n"
    for p in $STEAM_PKGS; do
        printf "  $(status_icon pkg_installed "$p") $p\n"
    done
    printf "\n"

    # Stage 10 - Penpot
    printf "  ${C_YELLOW}Stage 10 — Penpot (Design Tool)${C_RESET}\n"
    printf "  $(status_icon command_exists podman-compose) podman-compose\n"
    printf "  $(status_icon podman_container_running penpot-frontend) penpot (container)\n"
    printf "\n"
}

# ────────────────────────────────────────────────────────────────────────────
#  Stage 1 — Essential (apps needed right after fresh OS install)
# ────────────────────────────────────────────────────────────────────────────

stage_1_essential() {
    header "Stage 1: Essential (${DISTRO_ID^})"
    update_pkg_cache
    sudo_run $UPGRADE_CMD

    cecho "$C_CYAN" "[*] Installing Nano..."
    pkg_install nano

    cecho "$C_CYAN" "[*] Installing Timeshift (system backup)..."
    pkg_install timeshift

    cecho "$C_CYAN" "[*] Installing btop (system monitor)..."
    pkg_install btop

    cecho "$C_CYAN" "[*] Installing Fastfetch (system info)..."
    pkg_install fastfetch 2>/dev/null || {
        cecho "$C_YELLOW" "[!] fastfetch not in distro repos — downloading binary..."
        local ff_arch
        ff_arch=$(uname -m)
        case "$ff_arch" in
            x86_64|amd64) ff_arch="amd64" ;;
            aarch64|arm64) ff_arch="aarch64" ;;
            *)  cecho "$C_RED" "[!] Unsupported arch: $ff_arch — skipping fastfetch"
                true
                ;;
        esac
        if [[ "$ff_arch" == "amd64" || "$ff_arch" == "aarch64" ]]; then
            curl -fsSL "https://github.com/fastfetch-cli/fastfetch/releases/latest/download/fastfetch-linux-${ff_arch}.tar.gz" -o /tmp/fastfetch.tar.gz
            tar -xzf /tmp/fastfetch.tar.gz -C /tmp
            sudo cp "/tmp/fastfetch-linux-${ff_arch}/usr/bin/fastfetch" /usr/local/bin/
            sudo chmod +x /usr/local/bin/fastfetch
            rm -rf /tmp/fastfetch*
            cecho "$C_GREEN" "[✓] Fastfetch installed from GitHub release."
        fi
    }

    cecho "$C_CYAN" "[*] Installing Fresh editor..."
    curl -fsSL https://raw.githubusercontent.com/sinelaw/fresh/refs/heads/master/scripts/install.sh | sh

    cecho "$C_CYAN" "[*] Installing Superfile (TUI file manager)..."
    if command_exists spf; then
        cecho "$C_YELLOW" "[*] superfile already installed — skipping"
    else
        bash -c "$(curl -sLo- https://superfile.dev/install.sh)"
        cecho "$C_GREEN" "[✓] Superfile installed — launch with: spf"
    fi

    cecho "$C_CYAN" "[*] Installing NVIDIA drivers..."
    install_nvidia_drivers

    stage_1_network_firewall

    cecho "$C_GREEN" "[*] Stage 1 complete."
    cecho "$C_CYAN" "[*] A REBOOT is recommended now if NVIDIA drivers were just installed."
}

# ────────────────────────────────────────────────────────────────────────────
#  Stage 1b — Network & Firewall
# ────────────────────────────────────────────────────────────────────────────

stage_1_network_firewall() {
    header "Stage 1b: Network & Firewall"

    # ── A. firewalld ──
    cecho "$C_CYAN" "[*] Installing firewalld..."
    pkg_install $FIREWALL_PKGS

    cecho "$C_CYAN" "[*] Starting firewalld..."
    sudo_run systemctl enable --now firewalld

    cecho "$C_CYAN" "[*] Configuring firewalld rules..."
    # Block all incoming by default, allow established + related
    sudo_run firewall-cmd --set-default-zone=block
    # Allow SSH (for remote management)
    sudo_run firewall-cmd --permanent --add-service=ssh
    # Allow HTTP/HTTPS (for dev servers, APIs)
    sudo_run firewall-cmd --permanent --add-service=http
    sudo_run firewall-cmd --permanent --add-service=https
    # Reload to apply
    sudo_run firewall-cmd --reload

    cecho "$C_GREEN" "[*] firewalld configured — SSH, HTTP, HTTPS allowed."

    # ── B. Static IP for ethernet ──
    echo ""
    read -r -p "[?] Configure static IP for ethernet? [y/N]: " cfg_eth
    if [[ "$cfg_eth" =~ ^[yY] ]]; then
        local eth_iface
        eth_iface=$(ip -o link show | awk -F': ' '/state UP/ {print $2; exit}')
        if [[ -z "$eth_iface" ]]; then
            cecho "$C_YELLOW" "[!] No active ethernet interface detected — skipping"
        else
            cecho "$C_CYAN" "[*] Detected interface: $eth_iface"
            read -r -p "[?] IP address (e.g., 192.168.1.100/24): " eth_ip
            read -r -p "[?] Gateway (e.g., 192.168.1.1): " eth_gw
            read -r -p "[?] DNS (e.g., 8.8.8.8, 1.1.1.1): " eth_dns

            sudo_run nmcli con mod "$eth_iface" ipv4.method manual \
                ipv4.addresses "$eth_ip" \
                ipv4.gateway "$eth_gw" \
                ipv4.dns "$eth_dns" 2>/dev/null || {
                # Fallback: try connection name matching interface name
                local con_name
                con_name=$(nmcli -t -f NAME,DEVICE con show --active 2>/dev/null | grep ":${eth_iface}$" | cut -d: -f1)
                if [[ -n "$con_name" ]]; then
                    sudo_run nmcli con mod "$con_name" ipv4.method manual \
                        ipv4.addresses "$eth_ip" \
                        ipv4.gateway "$eth_gw" \
                        ipv4.dns "$eth_dns"
                else
                    cecho "$C_RED" "[!] Could not find connection profile for $eth_iface"
                fi
            }
            cecho "$C_GREEN" "[*] Static IP configured for $eth_iface — reconnect or reboot to apply."
        fi
    fi

    # ── C. Wi-Fi connection ──
    echo ""
    read -r -p "[?] Connect to Wi-Fi network? [y/N]: " cfg_wifi
    if [[ "$cfg_wifi" =~ ^[yY] ]]; then
        local wifi_iface
        wifi_iface=$(detect_wireless_interface)
        if [[ -z "$wifi_iface" ]]; then
            cecho "$C_YELLOW" "[!] No wireless interface detected — skipping Wi-Fi setup"
        else
            cecho "$C_CYAN" "[*] Detected wireless interface: $wifi_iface"
            cecho "$C_CYAN" "[*] Scanning Wi-Fi networks..."
            nmcli device wifi list
            read -r -p "[?] SSID: " wifi_ssid
            read -r -s -p "[?] Password: " wifi_pass
            echo ""

            nmcli device wifi connect "$wifi_ssid" password "$wifi_pass" 2>/dev/null || {
                sudo_run nmcli device wifi connect "$wifi_ssid" password "$wifi_pass" 2>/dev/null || {
                    cecho "$C_RED" "[!] Wi-Fi connection failed — check SSID/password and try manually"
                }
            }
        fi
    fi

    cecho "$C_GREEN" "[*] Network & Firewall complete."
}

# ────────────────────────────────────────────────────────────────────────────
#  Stage 2 — i3 Setup (i3wm without DE, dark theme, polybar, fonts)
# ────────────────────────────────────────────────────────────────────────────

stage_2_i3_setup() {
    header "Stage 2: i3 Setup (${DISTRO_ID^})"

    cecho "$C_CYAN" "[*] Installing Xorg..."
    pkg_install $XORG_PKGS

    cecho "$C_CYAN" "[*] Installing i3 Window Manager..."
    pkg_install $I3_PKGS

    stage_2_i3_config
    stage_2_fonts_theming
    stage_2_desktop_tools
    stage_2_opencode
    stage_2_lan_md_viewer
    stage_2_cleanup

    cecho "$C_GREEN" "[*] Stage 2 complete."
    cecho "$C_CYAN" "[*] Restart i3 (\$mod+Shift+r) to apply all changes."
}

# ── Stage 2a — Core Configuration ──

stage_2_i3_config() {
    header "Stage 2a: Configuration"

    cecho "$C_CYAN" "[*] Creating ~/.xinitrc..."
    echo 'exec i3' > "$HOME/.xinitrc"
    chmod +x "$HOME/.xinitrc"

    cecho "$C_CYAN" "[*] Adding auto-startx to ~/.bash_profile..."
    if ! grep -q 'startx' "$HOME/.bash_profile" 2>/dev/null; then
        echo 'if [ -z "$DISPLAY" ] && [ "$(tty)" = "/dev/tty1" ]; then startx; fi' >> "$HOME/.bash_profile"
    fi

    cecho "$C_CYAN" "[*] Installing & configuring XRDP..."
    pkg_install $XRDP_PKGS
    echo '#!/bin/sh
exec i3' > "$HOME/.xsession"
    chmod +x "$HOME/.xsession"
    sudo_run systemctl restart xrdp

    # ── Dynamic xrandr configuration ──
    cecho "$C_CYAN" "[*] Configuring display layout..."
    local xrandr_line=""
    local displays
    displays=$(detect_displays)
    if [[ -n "$displays" ]]; then
        cecho "$C_CYAN" "[*] Detected displays:"
        local display_num=0
        local primary_set=false
        while IFS=: read -r name mode rate; do
            display_num=$((display_num + 1))
            local pos_x=0
            local pos_y=0
            if [[ "$primary_set" == "false" ]]; then
                pos_y=0
                primary_set=true
                cecho "$C_GREEN" "  [$display_num] $name — $mode @ $rate (PRIMARY)"
            else
                # Position subsequent displays to the right of the previous one
                local prev_width
                prev_width=$(echo "$mode" | cut -d'x' -f1)
                pos_x=$prev_width
                cecho "$C_CYAN" "  [$display_num] $name — $mode @ $rate (at +${pos_x}x0)"
            fi
            xrandr_line+=" --output $name --mode $mode --rate $rate --pos ${pos_x}x${pos_y} --primary"
        done <<< "$displays"
        # Remove leading " --output"
        xrandr_line="${xrandr_line# --}"
        cecho "$C_GREEN" "[✓] xrandr command: xrandr$xrandr_line"
    else
        cecho "$C_YELLOW" "[!] No displays detected — skipping xrandr configuration"
        cecho "$C_YELLOW" "    You can configure displays manually later in ~/.config/i3/config"
    fi

    # Add xrandr to i3 config if displays were detected
    if [[ -n "$xrandr_line" ]]; then
        if ! grep -q 'xrandr.*--output' "$I3_CONFIG" 2>/dev/null; then
            echo "exec xrandr $xrandr_line" >> "$I3_CONFIG"
            cecho "$C_GREEN" "[✓] xrandr configuration added to i3 config"
        else
            cecho "$C_YELLOW" "[*] xrandr already configured in i3 config — skipping"
        fi
    fi

    cecho "$C_GREEN" "[*] Configuration complete."
}

# ── Stage 2b — Fonts & Theming ──

stage_2_fonts_theming() {
    header "Stage 2b: Fonts & Theming"

    cecho "$C_CYAN" "[*] Installing font packages..."
    pkg_install $FONT_PKGS

    cecho "$C_CYAN" "[*] Installing JetBrains Mono..."
    mkdir -p "$FONTS_DIR"
    if ! dir_has_files "$FONTS_DIR"; then
        cd /tmp
        curl -sL -o jetbrains-mono.zip \
            https://download.jetbrains.com/fonts/JetBrainsMono-2.304.zip
        python3 -m zipfile -e jetbrains-mono.zip jetbrains-mono 2>/dev/null
        mv jetbrains-mono/fonts/ttf/*.ttf "$FONTS_DIR/" 2>/dev/null || true
        rm -rf /tmp/jetbrains-mono*
        fc-cache -f "$FONTS_DIR" 2>/dev/null || true
    else
        cecho "$C_YELLOW" "[*] JetBrains Mono already installed — skipping"
    fi

    # ── MesloLGL Nerd Font (required for polybar icons) ──
    cecho "$C_CYAN" "[*] Installing MesloLGL Nerd Font (polybar icons)..."
    local NERD_FONT_DIR="$HOME/.local/share/fonts/Meslo-Nerd"
    if ! dir_has_files "$NERD_FONT_DIR"; then
        mkdir -p "$NERD_FONT_DIR"
        cd /tmp
        local NERD_FONT_URL="https://github.com/ryanoasis/nerd-fonts/releases/latest/download/MesloLGL.zip"
        if curl -sL -o meslo-nerd.zip "$NERD_FONT_URL" 2>/dev/null && [[ -s meslo-nerd.zip ]]; then
            python3 -m zipfile -e meslo-nerd.zip meslo-nerd 2>/dev/null
            mv meslo-nerd/TTF/*.ttf "$NERD_FONT_DIR/" 2>/dev/null || true
            rm -rf /tmp/meslo-nerd* /tmp/meslo-nerd.zip
            fc-cache -f "$NERD_FONT_DIR" 2>/dev/null || true
            cecho "$C_GREEN" "[✓] MesloLGL Nerd Font installed to $NERD_FONT_DIR"
        else
            cecho "$C_YELLOW" "[!] MesloLGL Nerd Font download failed — polybar icons may not render"
            cecho "$C_YELLOW" "    Install manually: https://github.com/ryanoasis/nerd-fonts/releases"
        fi
    else
        cecho "$C_YELLOW" "[*] MesloLGL Nerd Font already installed — skipping"
    fi

    cecho "$C_CYAN" "[*] Installing GTK theme and icons..."
    pkg_install $THEME_PKGS

    # Determine theme name based on distro
    local gtk_theme="Orchis-Dark"
    if [[ "$DISTRO_ID" == "fedora" ]]; then
        gtk_theme="Materia-dark"
    fi

    cecho "$C_CYAN" "[*] Creating GTK3 config..."
    mkdir -p "$GTK3_DIR"
    cat > "$GTK3_DIR/settings.ini" << EOF
[Settings]
gtk-theme-name=$gtk_theme
gtk-icon-theme-name=Papirus-Dark
gtk-font-name=Ubuntu 11
gtk-cursor-theme-name=DMZ-Black
gtk-application-prefer-dark-theme=1
EOF

    cecho "$C_CYAN" "[*] Creating GTK2 config..."
    cat > "$HOME/.gtkrc-2.0" << EOF
gtk-theme-name="$gtk_theme"
gtk-icon-theme-name="Papirus-Dark"
gtk-font-name="Ubuntu 11"
gtk-cursor-theme-name="DMZ-Black"
EOF

    cecho "$C_CYAN" "[*] Creating GTK4 config..."
    mkdir -p "$GTK4_DIR"
    cat > "$GTK4_DIR/settings.ini" << EOF
[Settings]
gtk-theme-name=$gtk_theme
gtk-icon-theme-name=Papirus-Dark
gtk-font-name=Ubuntu 11
gtk-application-prefer-dark-theme=1
EOF

    cecho "$C_CYAN" "[*] Installing & configuring xsettingsd..."
    pkg_install xsettingsd
    mkdir -p "$XSETTINGSD_DIR"
    cat > "$XSETTINGSD_DIR/xsettingsd.conf" << EOF
Net/ThemeName "$gtk_theme"
Net/IconThemeName "Papirus-Dark"
EOF

    if grep -q 'xsettingsd' "$I3_CONFIG" 2>/dev/null; then
        cecho "$C_YELLOW" "[*] xsettingsd exec already in i3 config — skipping"
    else
        sed -i '/exec_always.*polybar.*launch/i exec_always --no-startup-id xsettingsd' "$I3_CONFIG" 2>/dev/null || true
    fi

    cecho "$C_CYAN" "[*] Setting GTK_THEME in ~/.profile..."
    if ! grep -q 'GTK_THEME' "$HOME/.profile" 2>/dev/null; then
        echo "export GTK_THEME=$gtk_theme" >> "$HOME/.profile"
    fi

    cecho "$C_CYAN" "[*] Configuring KDE apps to use GTK theme..."
    local KDEGLOBALS="$HOME/.config/kdeglobals"
    if [[ ! -f "$KDEGLOBALS" ]]; then
        mkdir -p "$(dirname "$KDEGLOBALS")"
        cat > "$KDEGLOBALS" << 'KDEOF'
[$Version]
update_info=filepicker.upd:filepicker-remove-old-previews-entry
KDEOF
    fi
    if ! grep -q '^\[GTK\]' "$KDEGLOBALS" 2>/dev/null; then
        cat >> "$KDEGLOBALS" << EOF

[GTK]
Style=$gtk_theme
Icons=Papirus-Dark
FontName=Ubuntu
CursorTheme=DMZ-Black
PreferDark=True
EOF
        cecho "$C_GREEN" "[✓] kdeglobals [GTK] section added"
    else
        cecho "$C_YELLOW" "[*] kdeglobals [GTK] section already exists — skipping"
    fi

    cecho "$C_GREEN" "[*] Fonts & Theming complete."
}

# ── Stage 2c — Desktop Tools (Polybar, Rofi, Clipboard, Flatpak, Qt, KDE Connect) ──

stage_2_desktop_tools() {
    header "Stage 2c: Desktop Tools"

    cecho "$C_CYAN" "[*] Installing terminal & utilities..."
    pkg_install $I3_TOOL_PKGS

    cecho "$C_CYAN" "[*] Installing & configuring Polybar..."
    pkg_install polybar
    mkdir -p "$POLYBAR_DIR"
    if [[ ! -f "$POLYBAR_DIR/config.ini" ]]; then
        cp /usr/share/doc/polybar/examples/config.ini "$POLYBAR_DIR/config.ini" 2>/dev/null || true
        sed -i 's/\[bar\/example\]/[bar\/top]/' "$POLYBAR_DIR/config.ini" 2>/dev/null || true
        sed -i 's/; wm-restack = i3/wm-restack = i3/' "$POLYBAR_DIR/config.ini" 2>/dev/null || true
    fi

    # Clipboard preview script (outputs icon; click opens clipboard manager)
    if [[ ! -f "$POLYBAR_DIR/clipboard-preview.sh" ]]; then
        cat > "$POLYBAR_DIR/clipboard-preview.sh" << 'CLIPEOF'
#!/bin/bash
# Clipboard icon for polybar — outputs the icon; click opens the clipboard manager.
echo "󰅌"
CLIPEOF
        chmod +x "$POLYBAR_DIR/clipboard-preview.sh"
    fi

    # Clipboard open script (opens popup, moves it just below the bar)
    if [[ ! -f "$POLYBAR_DIR/clipboard-open.sh" ]]; then
        cat > "$POLYBAR_DIR/clipboard-open.sh" << 'OPENEOF'
#!/bin/bash
# Open xfce4-popup-clipman and move it just below the clipboard icon (far right of bar).
# Screen is 1366x768; bar is at top (~42pt). Icon is at far right.
# The clipboard manager window is ~442x551; place it right-aligned just below the bar.
xfce4-popup-clipman &
sleep 0.5
# Find the clipboard manager window (the large one)
WID=$(xdotool search --name "Clipman" 2>/dev/null | while read W; do
    GEO=$(xdotool getwindowgeometry "$W" 2>/dev/null)
    if echo "$GEO" | grep -q "Geometry: 4[0-9][0-9]x"; then
        echo "$W"
        break
    fi
done)
if [ -n "$WID" ]; then
    # Move window to just below the bar, right-aligned
    xdotool windowmove "$WID" 924 36
    # Raise it above the fullscreen browser (i3 doesn't manage this window)
    xdotool windowraise "$WID" 2>/dev/null
fi
OPENEOF
        chmod +x "$POLYBAR_DIR/clipboard-open.sh"
    fi

    if [[ ! -f "$POLYBAR_DIR/launch.sh" ]]; then
        cat > "$POLYBAR_DIR/launch.sh" << 'EOF'
#!/bin/sh
killall -q polybar
while pgrep -x polybar >/dev/null; do sleep 0.2; done
polybar top &
EOF
        chmod +x "$POLYBAR_DIR/launch.sh"
    fi

    if ! grep -q 'polybar/launch.sh' "$I3_CONFIG" 2>/dev/null; then
        echo 'exec_always --no-startup-id ~/.config/polybar/launch.sh' >> "$I3_CONFIG"
    fi

    cecho "$C_CYAN" "[*] Installing Rofi..."
    pkg_install rofi

    cecho "$C_CYAN" "[*] Installing screenshot tool..."
    pkg_install xfce4-screenshooter

    cecho "$C_CYAN" "[*] Installing Clipboard Manager ($CLIPBOARD_PKG)..."
    pkg_install "$CLIPBOARD_PKG"
    if ! grep -q 'xfce4-clipman' "$I3_CONFIG" 2>/dev/null; then
        cat >> "$I3_CONFIG" << 'EOF'
# Clipboard manager (history + popup)
exec_always --no-startup-id xfce4-clipman
bindsym $mod+c exec --no-startup-id xfce4-popup-clipman
EOF
        cecho "$C_GREEN" "[✓] Clipboard manager bound to \$mod+c"
    else
        cecho "$C_YELLOW" "[*] Clipboard manager already in i3 config — skipping"
    fi

    cecho "$C_CYAN" "[*] Installing Flatpak and launcher..."
    pkg_install flatpak
    mkdir -p "$HOME/bin"
    if [[ ! -f "$HOME/bin/flatpak-dmenu" ]]; then
        cat > "$HOME/bin/flatpak-dmenu" << 'EOF'
#!/bin/sh
app=$(flatpak list --app --columns=application | dmenu -i -p "Flatpak:")
[ -n "$app" ] && flatpak run "$app"
EOF
        chmod +x "$HOME/bin/flatpak-dmenu"
    fi

    if ! grep -q 'flatpak-dmenu' "$I3_CONFIG" 2>/dev/null; then
        sed -i '/complete it with my requirements/i # Launch Flatpak apps via dmenu\nbindsym $mod+Shift+f exec --no-startup-id flatpak-dmenu' "$I3_CONFIG" 2>/dev/null || true
    fi

    sudo_run flatpak override --filesystem=~/.config/gtk-3.0 2>/dev/null || true
    sudo_run flatpak override --env=GTK_THEME=$gtk_theme 2>/dev/null || true

    cecho "$C_CYAN" "[*] Configuring Qt theme integration..."
    pkg_install $QT_PKGS
    if ! grep -q 'QT_QPA_PLATFORMTHEME' "$HOME/.profile" 2>/dev/null; then
        echo 'export QT_QPA_PLATFORMTHEME=qt5ct' >> "$HOME/.profile"
    fi
    if ! grep -q 'XDG_CURRENT_DESKTOP' "$HOME/.profile" 2>/dev/null; then
        echo 'export XDG_CURRENT_DESKTOP=KDE' >> "$HOME/.profile"
    fi
    mkdir -p "$HOME/.config/qt5ct" "$HOME/.config/qt5ct/colors"
    if [[ ! -f "$HOME/.config/qt5ct/colors/darker.ini" ]]; then
        cat > "$HOME/.config/qt5ct/colors/darker.ini" << 'QTCOLOR'
[ColorScheme]
active_colors=#ff2d2d2d, #ff424242, #ff1a1a1a, #ff1a1a1a, #ff3a3a3a, #ff2d2d2d, #ffdddddd, #ffdddddd, #ff2d2d2d, #ff1a1a1a, #ff262626, #ff0a0a0a, #ff3a3a3a, #ffdddddd, #ff8c8c8c, #ff424242, #ff262626, #ffdddddd, #ff333333, #ff4d4d4d
disabled_colors=#ff5a5a5a, #ff4a4a4a, #ff3a3a3a, #ff3a3a3a, #ff4a4a4a, #ff5a5a5a, #ff8a8a8a, #ff8a8a8a, #ff5a5a5a, #ff3a3a3a, #ff4a4a4a, #ff3a3a3a, #ff4a4a4a, #ff8a8a8a, #ff6a6a6a, #ff4a4a4a, #ff4a4a4a, #ff8a8a8a, #ff5a5a5a, #ff5a5a5a
inactive_colors=#ff3a3a3a, #ff424242, #ff2a2a2a, #ff2a2a2a, #ff3a3a3a, #ff3a3a3a, #ffdddddd, #ffdddddd, #ff3a3a3a, #ff2a2a2a, #ff3a3a3a, #ff1a1a1a, #ff4a4a4a, #ffdddddd, #ff8c8c8c, #ff424242, #ff3a3a3a, #ffdddddd, #ff3a3a3a, #ff4d4d4d
QTCOLOR
    fi
    if [[ ! -f "$HOME/.config/qt5ct/qt5ct.conf" ]]; then
        cat > "$HOME/.config/qt5ct/qt5ct.conf" << QT5EOF
[Appearance]
color_scheme_path=$HOME/.config/qt5ct/colors/darker.ini
icon_theme=Papirus-Dark
standard_dialogs=default
style=Fusion

[Interface]
useResourceManager=true

[Palette]
standard_dialogs=default
QT5EOF
        cecho "$C_GREEN" "[✓] qt5ct configured with Fusion + dark palette"
    fi

    cecho "$C_CYAN" "[*] Installing KDE Connect (phone-desktop integration)..."
    pkg_install "$KDECONNECT_PKG"
    cecho "$C_CYAN" "[*] Opening KDE Connect firewall ports (1714-1764)..."
    sudo_run firewall-cmd --permanent --zone=public --add-port=1714-1764/tcp 2>/dev/null || true
    sudo_run firewall-cmd --permanent --zone=public --add-port=1714-1764/udp 2>/dev/null || true
    sudo_run firewall-cmd --reload 2>/dev/null || true

    cecho "$C_GREEN" "[*] Desktop Tools complete."
}

# ── Stage 2d — opencode CLI ──

stage_2_opencode() {
    header "Stage 2d: opencode CLI"

    cecho "$C_CYAN" "[*] Installing opencode CLI..."
    if ! command -v opencode &>/dev/null && [[ ! -f ~/.opencode/bin/opencode ]]; then
        eval "$OPENCODE_INSTALL"
        cecho "$C_CYAN" "[*] opencode installed — restart shell or source ~/.bashrc for PATH"
    else
        cecho "$C_YELLOW" "[*] opencode already installed — skipping"
    fi

    cecho "$C_GREEN" "[*] opencode complete."
}

# ── Stage 2e — LAN MD Viewer (copyparty) ──

stage_2_lan_md_viewer() {
    header "Stage 2e: LAN MD Viewer"

    cecho "$C_CYAN" "[*] Installing copyparty..."
    # Download copyparty-sfx.py and place in PATH as 'copyparty'
    if sudo curl -fsSL "https://github.com/9001/copyparty/releases/latest/download/copyparty-sfx.py" -o /usr/local/bin/copyparty 2>/dev/null && sudo chmod +x /usr/local/bin/copyparty; then
        cecho "$C_GREEN" "[✓] copyparty installed from GitHub release."
    else
        cecho "$C_YELLOW" "[!] GitHub download failed — trying pip..."
        python3 -m pip install --user -U copyparty 2>/dev/null && {
            cecho "$C_GREEN" "[✓] copyparty installed via pip."
        } || {
            cecho "$C_YELLOW" "[!] pip install also failed. Install manually:"
            cecho "$C_YELLOW" "    sudo curl -L https://github.com/9001/copyparty/releases/latest/download/copyparty-sfx.py -o /usr/local/bin/copyparty"
            cecho "$C_YELLOW" "    sudo chmod +x /usr/local/bin/copyparty"
        }
    fi

    # Ensure firewall allows copyparty port and wireless interface is in public zone
    if command -v firewall-cmd &>/dev/null; then
        local copyparty_iface
        copyparty_iface=$(detect_wireless_interface)
        if [[ -n "$copyparty_iface" ]]; then
            sudo firewall-cmd --permanent --zone=public --add-interface="$copyparty_iface" 2>/dev/null || true
            cecho "$C_GREEN" "[✓] Firewall: port 3923 opened + $copyparty_iface added to public zone."
        else
            cecho "$C_YELLOW" "[!] No wireless interface detected — skipping interface zone assignment"
        fi
        sudo firewall-cmd --permanent --zone=public --add-port=3923/tcp 2>/dev/null || true
        sudo firewall-cmd --reload 2>/dev/null || true
    fi

    cecho "$C_GREEN" "[*] LAN MD Viewer complete."
}

# ── Stage 2f — Post-Install Cleanup ──

stage_2_cleanup() {
    header "Stage 2f: Post-Install Cleanup"

    echo "[*] Checking ~/.profile for duplicate PATH..."
    local line
    line="export PATH=\"\$HOME/bin:\$PATH\""
    if grep -F "$line" "$HOME/.profile" | grep -q '.'; then
        local count
        count=$(grep -cF "$line" "$HOME/.profile" 2>/dev/null || echo 0)
        if [[ "$count" -gt 1 ]]; then
            echo "[*] Removing duplicate PATH line..."
            sed -i "\|$line|d" "$HOME/.profile"
        fi
    fi

    echo "[*] Checking auto-startx state..."
    if grep -qE '^[^#]*startx' "$HOME/.bash_profile" 2>/dev/null; then
        echo "[!] Auto-startx is ENABLED — comment it out with:"
        echo "    sed -i '/startx/ s/^/#/' ~/.bash_profile"
    else
        echo "[*] Auto-startx is commented or not present"
    fi

    # ── Generate .gitignore for dotfiles repo ──
    cecho "$C_CYAN" "[*] Generating .gitignore for dotfiles..."
    local gitignore_file="$HOME/.gitignore"
    if [[ ! -f "$gitignore_file" ]]; then
        cat > "$gitignore_file" << 'GITIGNORE'
# Dotfiles .gitignore
# Generated by i3wm-setup-utility.sh

# Secrets and credentials
*.key
*.pem
id_rsa*
*.p12
*.pfx
.env
*.secret

# OS files
.DS_Store
Thumbs.db

# Editor files
*.swp
*.swo
*~
.idea/
.vscode/

# Build artifacts
*.o
*.so
*.a

# Cache
.cache/
.npm/
.yarn/
__pycache__/

# Local data (not tracked)
data/
venvs/
.venv/

# Logs
*.log
_logs/
GITIGNORE
        cecho "$C_GREEN" "[✓] .gitignore created at $gitignore_file"
    else
        cecho "$C_YELLOW" "[*] .gitignore already exists — skipping"
    fi

    # ── Generate README for dotfiles repo ──
    cecho "$C_CYAN" "[*] Generating README.md for dotfiles..."
    local readme_file="$HOME/_dotfiles/README.md"
    if [[ ! -f "$readme_file" ]]; then
        mkdir -p "$(dirname "$readme_file")"
        cat > "$readme_file" << READMEEOF
# VVG ONLINE — i3wm Dotfiles

Automated i3wm dotfiles generated by i3wm-setup-utility.sh

## Generated on
$(date '+%Y-%m-%d %H:%M:%S %Z')

## Hostname
$(hostname)

## Distribution
$(cat /etc/os-release 2>/dev/null | grep PRETTY_NAME | cut -d= -f2 | tr -d '"')

## Kernel
$(uname -r)

## Installed Fonts
- JetBrains Mono
- MesloLGL Nerd Font (polybar icons)
- IBM Plex (Sans, Mono, Serif)
- EB Garamond
- DejaVu
- Noto
- Roboto

## Polybar Modules
- xworkspaces
- weather
- net
- cpu
- memory
- pulseaudio
- xkeyboard
- datetime
- clipboard
- power

## Keybindings
- \$mod+Return — Terminal
- \$mod+c — Clipboard manager
- \$mod+Shift+space — Toggle floating
- \$mod+q — Kill window
- \$mod+1-0 — Switch workspace
- \$mod+Shift+1-0 — Move window to workspace

## Setup Instructions
1. Clone this repo to the target machine
2. Copy dotfiles to home directory:
   \`\`\`bash
   cp -r ~/.config ~/.bashrc ~/.profile ~/.xinitrc ~/.xprofile ~/.Xresources ~/.gitignore ~/
   \`\`\`
3. Install required packages using the setup utility
4. Restart i3 (\$mod+Shift+r)

## Notes
- MesloLGL Nerd Font is required for polybar icons
- xrandr configuration is hardware-specific
- LAN IPs in models.json may need updating for new networks
READMEEOF
        cecho "$C_GREEN" "[✓] README.md created at $readme_file"
    else
        cecho "$C_YELLOW" "[*] README.md already exists — skipping"
    fi

    echo ""
    header "Files Created"
    for f in \
        "$HOME/.xinitrc" \
        "$HOME/.xsession" \
        "$HOME/.gtkrc-2.0" \
        "$GTK3_DIR/settings.ini" \
        "$GTK4_DIR/settings.ini" \
        "$XSETTINGSD_DIR/xsettingsd.conf" \
        "$POLYBAR_DIR/config.ini" \
        "$POLYBAR_DIR/launch.sh" \
        "$I3_CONFIG"; do
        printf "  $(status_icon file_exists "$f") %s\n" "$f"
    done

    echo ""
    echo "[*] Cleanup complete."
}

# ────────────────────────────────────────────────────────────────────────────
#  Stage 3 — Flatpak + Browsers
# ────────────────────────────────────────────────────────────────────────────

stage_3_flatpak_browsers() {
    header "Stage 3: Flatpak + Browsers"

    cecho "$C_CYAN" "[*] Adding flathub remote..."
    flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo

    cecho "$C_CYAN" "[*] Installing Zen Browser (Flatpak)..."
    flatpak install -y flathub io.github.zen_browser.zen || true

    cecho "$C_CYAN" "[*] Installing Microsoft Edge (Flatpak)..."
    flatpak install -y flathub com.microsoft.Edge || true

    cecho "$C_CYAN" "[*] Installing OBS Studio (Flatpak)..."
    flatpak install -y flathub com.obsproject.Studio || true

    cecho "$C_GREEN" "[*] Stage 3 complete."
}

# ────────────────────────────────────────────────────────────────────────────
#  Stage 4 — Coding + Productivity
# ────────────────────────────────────────────────────────────────────────────

stage_4_coding_productivity() {
    header "Stage 4: Coding + Productivity"

    cecho "$C_CYAN" "[*] Installing VSCode Insiders..."
    eval "$VSCODE_INSTALL" || true

    cecho "$C_CYAN" "[*] Installing Zed..."
    eval "$ZED_INSTALL" || true

    cecho "$C_CYAN" "[*] Installing design tools..."
    pkg_install $DESIGN_PKGS

    cecho "$C_CYAN" "[*] Installing Blender (Flatpak)..."
    flatpak install -y flathub org.blender.Blender || true

    cecho "$C_CYAN" "[*] Installing productivity tools..."
    pkg_install $PROD_PKGS

    cecho "$C_CYAN" "[*] Installing media tools..."
    pkg_install $MEDIA_PKGS

    cecho "$C_CYAN" "[*] Installing Tixati..."
    case "$PKG_MGR" in
        apt)
            cd /tmp
            wget -q "https://download2.tixati.com/download/tixati-3.42-1_amd64.deb" 2>/dev/null && \
            sudo dpkg -i tixati-3.42-1_amd64.deb 2>/dev/null || \
            cecho "$C_YELLOW" "[!] Tixati .deb download failed — see https://tixati.com/linux"
            rm -f /tmp/tixati-3.42-1_amd64.deb 2>/dev/null
            cd - &>/dev/null
            ;;
        dnf)
            cd /tmp
            wget -q "https://download2.tixati.com/download/tixati-3.42-1.x86_64.rpm" 2>/dev/null && \
            sudo dnf install -y tixati-3.42-1.x86_64.rpm 2>/dev/null || \
            cecho "$C_YELLOW" "[!] Tixati .rpm download failed — see https://tixati.com/linux"
            rm -f /tmp/tixati-3.42-1.x86_64.rpm 2>/dev/null
            cd - &>/dev/null
            ;;
    esac

    stage_4_dev_runtimes

    cecho "$C_GREEN" "[*] Stage 4 complete."
}

# ── Stage 4a — Development Runtimes (nvm, .NET, Python) ──

stage_4_dev_runtimes() {
    header "Stage 4a: Development Runtimes"

    cecho "$C_CYAN" "[*] Installing nvm + Node.js LTS..."
    if [[ ! -d "$HOME/.nvm" ]]; then
        curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.4/install.sh | bash
        # Source nvm for the remainder of this script
        export NVM_DIR="$HOME/.nvm"
        [[ -s "$NVM_DIR/nvm.sh" ]] && \. "$NVM_DIR/nvm.sh"
        nvm install --lts 2>/dev/null || true
        cecho "$C_GREEN" "[✓] nvm + Node.js LTS installed."
    else
        cecho "$C_YELLOW" "[*] nvm already installed — skipping"
    fi

    cecho "$C_CYAN" "[*] Installing .NET SDK..."
    if ! command -v dotnet &>/dev/null; then
        local dotnet_script="/tmp/dotnet-install.sh"
        curl -L https://dot.net/v1/dotnet-install.sh -o "$dotnet_script"
        chmod +x "$dotnet_script"
        "$dotnet_script" --channel 8.0 2>/dev/null || true
        "$dotnet_script" --channel 9.0 2>/dev/null || true
        "$dotnet_script" --channel 10.0 2>/dev/null || true
        rm -f "$dotnet_script"
        # Add to PATH if not already there
        if ! grep -q 'DOTNET_ROOT' "$HOME/.profile" 2>/dev/null; then
            echo 'export DOTNET_ROOT=$HOME/.dotnet' >> "$HOME/.profile"
            echo 'export PATH=$DOTNET_ROOT:$PATH' >> "$HOME/.profile"
        fi
        cecho "$C_GREEN" "[✓] .NET SDK (8.0, 9.0, 10.0) installed."
    else
        cecho "$C_YELLOW" "[*] dotnet already installed — skipping"
    fi

    cecho "$C_CYAN" "[*] Setting up Python venv directory..."
    mkdir -p "$HOME/venvs"
    if ! grep -q 'venv' "$HOME/.bashrc" 2>/dev/null; then
        cat >> "$HOME/.bashrc" << 'EOF'
# Python venv helper
mkvenv() {
    local name="${1:-default}"
    python3 -m venv "$HOME/venvs/$name"
    echo "[✓] Created venv: $HOME/venvs/$name"
    echo "    Activate with: source $HOME/venvs/$name/bin/activate"
}
lsvenv() {
    ls -1 "$HOME/venvs" 2>/dev/null || echo "(no venvs yet)"
}
EOF
        cecho "$C_GREEN" "[✓] Python venv helpers added to ~/.bashrc"
    else
        cecho "$C_YELLOW" "[*] venv helpers already in ~/.bashrc — skipping"
    fi

    cecho "$C_GREEN" "[*] Development Runtimes complete."
}

# ────────────────────────────────────────────────────────────────────────────
#  Secrets management (generated once, reused across stages)
# ────────────────────────────────────────────────────────────────────────────

SECRETS_FILE="$HOME/.config/i3wm-setup/secrets.env"

_gen_password() {
    if command -v openssl &>/dev/null; then
        openssl rand -base64 24 | tr -dc 'a-zA-Z0-9' | head -c 20
    else
        tr -dc 'a-zA-Z0-9' < /dev/urandom | head -c 20
    fi
}

ensure_secrets() {
    local secrets_dir
    secrets_dir="$(dirname "$SECRETS_FILE")"
    mkdir -p "$secrets_dir"
    chmod 700 "$secrets_dir"

    if [[ ! -f "$SECRETS_FILE" ]]; then
        cecho "$C_CYAN" "[*] Generating service passwords → $SECRETS_FILE"
        ( umask 077
          {
            echo "# Auto-generated by _i3wm-setup-utility.sh — do not commit"
            echo "POSTGRES_PASSWORD=$(_gen_password)"
            echo "MYSQL_ROOT_PASSWORD=$(_gen_password)"
            echo "CODE_SERVER_PASSWORD=$(_gen_password)"
            echo "PENPOT_DB_PASSWORD=$(_gen_password)"
            echo "JUPYTER_TOKEN=$(_gen_password)"
          } > "$SECRETS_FILE"
        )
    fi
    chmod 600 "$SECRETS_FILE"
    # shellcheck disable=SC1090
    source "$SECRETS_FILE"
}

# ────────────────────────────────────────────────────────────────────────────
#  Stage 5 — Containers (Podman + Docker + self-hosted apps)
# ────────────────────────────────────────────────────────────────────────────

stage_5_containers() {
    header "Stage 5: Containers"
    ensure_secrets

    cecho "$C_CYAN" "[*] Installing Podman + podman-compose..."
    pkg_install $CONTAINER_PKGS

    cecho "$C_CYAN" "[*] Installing Docker..."
    pkg_install $DOCKER_PKGS
    sudo_run systemctl enable --now $DOCKER_SERVICE 2>/dev/null || true
    sudo_run usermod -aG docker "$USER" 2>/dev/null || true

    # Ensure podman is available for container deployment
    if ! command -v podman &>/dev/null; then
        cecho "$C_RED" "[!] podman is not installed — install failed, aborting Stage 5."
        return 1
    fi

    # Ensure data root
    local DATA_DIR="$HOME/data"
    mkdir -p "$DATA_DIR"

    # ── PostgreSQL ──
    cecho "$C_CYAN" "[*] Deploying PostgreSQL..."
    if podman_container_running postgres; then
        cecho "$C_YELLOW" "[*] postgres container already running — skipping"
    else
        mkdir -p "$DATA_DIR/postgres"
        podman run -d --name postgres --restart unless-stopped \
            -p 5432:5432 \
            -e POSTGRES_PASSWORD="$POSTGRES_PASSWORD" \
            -v "$DATA_DIR/postgres:/var/lib/postgresql/data:Z" \
            docker.io/library/postgres:17-alpine || \
        cecho "$C_RED" "[!] postgres container startup failed — check 'podman logs postgres'"
        firewalld_open_port 5432
    fi

    # ── MySQL ──
    cecho "$C_CYAN" "[*] Deploying MySQL..."
    if podman_container_running mysql; then
        cecho "$C_YELLOW" "[*] mysql container already running — skipping"
    else
        mkdir -p "$DATA_DIR/mysql"
        podman run -d --name mysql --restart unless-stopped \
            -p 3306:3306 \
            -e MYSQL_ROOT_PASSWORD="$MYSQL_ROOT_PASSWORD" \
            -e MYSQL_DATABASE=appdb \
            -v "$DATA_DIR/mysql:/var/lib/mysql:Z" \
            docker.io/library/mysql:8.0 || \
        cecho "$C_RED" "[!] mysql container startup failed — check 'podman logs mysql'"
        firewalld_open_port 3306
    fi

    # ── Code-Server (VSCode in browser) ──
    cecho "$C_CYAN" "[*] Deploying Code-Server..."
    if podman_container_running code-server; then
        cecho "$C_YELLOW" "[*] code-server container already running — skipping"
    else
        mkdir -p "$DATA_DIR/code-server/config"
        podman run -d --name code-server --restart unless-stopped --userns=keep-id \
            -p 8443:8443 \
            -e PUID="$(id -u)" \
            -e PGID="$(id -g)" \
            -e PASSWORD="$CODE_SERVER_PASSWORD" \
            -e SUDO_PASSWORD="$CODE_SERVER_PASSWORD" \
            -e DEFAULT_WORKSPACE=/config/workspace \
            -v "$DATA_DIR/code-server/config:/config:Z" \
            -v "$HOME/_public:/config/workspace:Z" \
            docker.io/linuxserver/code-server:latest || \
        cecho "$C_RED" "[!] code-server container startup failed — check 'podman logs code-server'"
        firewalld_open_port 8443
    fi

    # ── Jupyter Notebook ──
    cecho "$C_CYAN" "[*] Deploying Jupyter Notebook..."
    if podman_container_running jupyter; then
        cecho "$C_YELLOW" "[*] jupyter container already running — skipping"
    else
        mkdir -p "$DATA_DIR/jupyter"
        podman run -d --name jupyter --restart unless-stopped \
            -p 8888:8888 \
            -v "$DATA_DIR/jupyter:/home/jovyan/work:Z" \
            --userns=keep-id \
            quay.io/jupyter/base-notebook:latest \
            start-notebook.py --ServerApp.token="$JUPYTER_TOKEN" --ServerApp.password='' || \
        cecho "$C_RED" "[!] jupyter container startup failed — check 'podman logs jupyter'"
        firewalld_open_port 8888
    fi

    # ── Excalidraw ──
    cecho "$C_CYAN" "[*] Deploying Excalidraw..."
    if podman_container_running excalidraw; then
        cecho "$C_YELLOW" "[*] excalidraw container already running — skipping"
    else
        podman run -d --name excalidraw --restart unless-stopped \
            -p 3000:80 \
            excalidraw/excalidraw:latest || \
        cecho "$C_RED" "[!] excalidraw container startup failed — check 'podman logs excalidraw'"
        firewalld_open_port 3000
    fi

    # Apply all firewall rules
    firewalld_apply

    cecho "$C_GREEN" "[*] Stage 5 complete."
    cecho "$C_CYAN" "[*] Service credentials (stored in $SECRETS_FILE, chmod 600):"
    cecho "$C_CYAN" "    PostgreSQL:  user=postgres  password=$POSTGRES_PASSWORD"
    cecho "$C_CYAN" "    MySQL:       user=root      password=$MYSQL_ROOT_PASSWORD"
    cecho "$C_CYAN" "    Code-Server: password=$CODE_SERVER_PASSWORD"
    cecho "$C_CYAN" "    Jupyter:     token=$JUPYTER_TOKEN"
    cecho "$C_CYAN" "[*] Access URLs: http://localhost:3000 (Excalidraw), http://localhost:8888 (Jupyter)"
    cecho "$C_CYAN" "[*]            http://localhost:8443 (Code-Server)"
    cecho "$C_CYAN" "[*]            postgresql://localhost:5432, mysql://localhost:3306"
    cecho "$C_CYAN" "[*] Log out and back in for Docker group to take effect."
}

# ────────────────────────────────────────────────────────────────────────────
#  Stage 6 — Local LLM (llama.cpp, vLLM, ComfyUI, Hermes)
# ────────────────────────────────────────────────────────────────────────────

stage_6_local_llm() {
    header "Stage 6: Local LLM"

    local DATA_DIR="$HOME/data"

    # ── llama.cpp (build from source) ──
    cecho "$C_CYAN" "[*] Installing build dependencies..."
    pkg_install $LLM_BUILD_PKGS

    cecho "$C_CYAN" "[*] Building llama.cpp from source..."
    if command -v llama-cli &>/dev/null || command -v llama-server &>/dev/null; then
        cecho "$C_YELLOW" "[*] llama.cpp binaries already found — skipping build"
    else
        if [[ ! -d /tmp/llama.cpp ]]; then
            git clone --depth=1 https://github.com/ggerganov/llama.cpp /tmp/llama.cpp
        fi
        cd /tmp/llama.cpp
        # Use set +e so build failure doesn't exit the script
        set +e
        cmake -B build -DLLAMA_CUDA=OFF || cmake -B build
        cmake --build build --config Release -j "$(nproc)" && {
            sudo cp build/bin/llama-cli build/bin/llama-server /usr/local/bin/ 2>/dev/null
            cecho "$C_GREEN" "[✓] llama.cpp built and installed."
        } || {
            cecho "$C_YELLOW" "[!] llama.cpp build failed — see errors above"
        }
        set -e
        cd - &>/dev/null
    fi

    # ── vLLM (GPU container) ──
    cecho "$C_CYAN" "[*] Deploying vLLM (OpenAI-compatible inference)..."
    if podman_container_running vllm; then
        cecho "$C_YELLOW" "[*] vllm container already running — skipping"
    else
        mkdir -p "$HOME/.cache/huggingface"
        # Check for NVIDIA GPUs
        if command -v nvidia-smi &>/dev/null; then
            podman run -d --name vllm --restart unless-stopped \
                --device nvidia.com/gpu=all \
                --ipc=host \
                -p 8000:8000 \
                -v "$HOME/.cache/huggingface:/root/.cache/huggingface:Z" \
                docker.io/vllm/vllm-openai:latest \
                --model Qwen/Qwen2.5-7B-Instruct \
                --host 0.0.0.0 \
                --port 8000 \
                --gpu-memory-utilization 0.9 || \
            cecho "$C_RED" "[!] vLLM startup failed — check 'podman logs vllm'"
            firewalld_open_port 8000
        else
            cecho "$C_YELLOW" "[!] No NVIDIA GPU detected — vLLM requires GPU, skipping"
        fi
    fi

    # ── ComfyUI (GPU container) ──
    cecho "$C_CYAN" "[*] Deploying ComfyUI (image generation)..."
    if podman_container_running comfyui; then
        cecho "$C_YELLOW" "[*] comfyui container already running — skipping"
    else
        if command -v nvidia-smi &>/dev/null; then
            mkdir -p "$DATA_DIR/comfyui/models" "$DATA_DIR/comfyui/output" \
                    "$DATA_DIR/comfyui/input" "$DATA_DIR/comfyui/custom_nodes"
            podman run -d --name comfyui --restart unless-stopped \
                --device nvidia.com/gpu=all \
                --userns=keep-id \
                -p 8188:8188 \
                -v "$DATA_DIR/comfyui/models:/basedir/models:Z" \
                -v "$DATA_DIR/comfyui/output:/basedir/output:Z" \
                -v "$DATA_DIR/comfyui/input:/basedir/input:Z" \
                -v "$DATA_DIR/comfyui/custom_nodes:/basedir/custom_nodes:Z" \
                -e BASE_DIRECTORY=/basedir \
                -e WANTED_UID="$(id -u)" \
                -e WANTED_GID="$(id -g)" \
                docker.io/mmartial/comfyui-nvidia-docker:latest || \
            cecho "$C_RED" "[!] ComfyUI startup failed — check 'podman logs comfyui'"
            firewalld_open_port 8188
        else
            cecho "$C_YELLOW" "[!] No NVIDIA GPU detected — ComfyUI requires GPU, skipping"
        fi
    fi

    # ── Hermes Agent ──
    cecho "$C_CYAN" "[*] Deploying Hermes Agent..."
    if podman_container_running hermes; then
        cecho "$C_YELLOW" "[*] hermes container already running — skipping"
    else
        mkdir -p "$HOME/.hermes"
        podman run -d --name hermes --restart unless-stopped \
            -p 8642:8642 \
            -p 9119:9119 \
            -v "$HOME/.hermes:/opt/data:Z" \
            docker.io/nousresearch/hermes-agent:latest \
            gateway run || \
        cecho "$C_RED" "[!] Hermes Agent startup failed — check 'podman logs hermes'"
        firewalld_open_port 8642
        firewalld_open_port 9119
    fi

    # Apply firewall rules
    firewalld_apply

    cecho "$C_GREEN" "[*] Stage 6 complete."
    cecho "$C_CYAN" "[*] Services started: vLLM :8000, ComfyUI :8188, Hermes :8642/:9119"
    cecho "$C_CYAN" "[*] Access vLLM API: http://localhost:8000/v1/completions"
    cecho "$C_CYAN" "[*] Access ComfyUI:  http://localhost:8188"
    cecho "$C_CYAN" "[*] Access Hermes:   http://localhost:8642 (gateway) / :9119 (dashboard)"
}

# ────────────────────────────────────────────────────────────────────────────
#  Stage 7 — Gaming (Steam)
# ────────────────────────────────────────────────────────────────────────────

stage_7_gaming() {
    header "Stage 7: Gaming (Steam)"

    if [[ "$PKG_MGR" == "apt" ]]; then
        cecho "$C_CYAN" "[*] Enabling 32-bit architecture..."
        sudo_run dpkg --add-architecture i386
    fi
    update_pkg_cache

    cecho "$C_CYAN" "[*] Installing Steam..."
    pkg_install $STEAM_PKGS

    if [[ "$PKG_MGR" == "apt" ]]; then
        cecho "$C_CYAN" "[*] Installing NVIDIA 32-bit libraries..."
        local nvidia_ver
        nvidia_ver=$(dpkg -l 2>/dev/null | awk '/^ii.*nvidia-driver-[0-9]+/ {pkg=$2; gsub(/.*nvidia-driver-/, "", pkg); gsub(/-.*/, "", pkg); print pkg}')
        if [[ -n "$nvidia_ver" ]]; then
            sudo_run apt install --no-install-recommends -y \
                "libnvidia-gl-${nvidia_ver}:i386" \
                "libnvidia-decode-${nvidia_ver}:i386" \
                "libnvidia-encode-${nvidia_ver}:i386" \
                "libnvidia-compute-${nvidia_ver}:i386" 2>/dev/null || \
            cecho "$C_YELLOW" "[!] NVIDIA 32-bit libs not available for driver version ${nvidia_ver} — skipping"
        fi
    fi

    cecho "$C_GREEN" "[*] Stage 7 complete."
    cecho "$C_CYAN" "[*] Run 'steam' to trigger first-launch downloads."
}

# ────────────────────────────────────────────────────────────────────────────
#  Stage 10 — Penpot (Design Tool, multi-container via podman-compose)
# ────────────────────────────────────────────────────────────────────────────

stage_10_penpot() {
    header "Stage 10: Penpot (Design Tool)"
    ensure_secrets

    local DATA_DIR="$HOME/data"

    cecho "$C_CYAN" "[*] Deploying Penpot (design tool)..."
    if podman_container_running penpot-frontend; then
        cecho "$C_YELLOW" "[*] penpot already running — skipping"
    else
        if command -v podman-compose &>/dev/null; then
            mkdir -p "$DATA_DIR/penpot/postgres" "$DATA_DIR/penpot/assets" "$DATA_DIR/penpot/compose"
            local PENPOT_COMPOSE="$DATA_DIR/penpot/compose/docker-compose.yaml"
            if [[ ! -f "$PENPOT_COMPOSE" ]]; then
                curl -fsSL "https://raw.githubusercontent.com/penpot/penpot/develop/docker/images/docker-compose.yaml" \
                    -o "$PENPOT_COMPOSE" 2>/dev/null || {
                    # Fallback: write a simplified compose
                    cecho "$C_YELLOW" "[!] Could not download official compose — using inline version"
                    cat > "$PENPOT_COMPOSE" << 'PENPOTEOF'
services:
  penpot-frontend:
    image: penpotapp/frontend:latest
    restart: unless-stopped
    ports:
      - "9001:8080"
    volumes:
      - penpot_assets:/opt/data/assets
    depends_on:
      - penpot-backend
      - penpot-exporter
    networks:
      - penpot
    environment:
      - PENPOT_FLAGS=enable-registration enable-login-with-password
      - PENPOT_PUBLIC_URI=http://localhost:9001

  penpot-backend:
    image: penpotapp/backend:latest
    restart: unless-stopped
    volumes:
      - penpot_assets:/opt/data/assets
    depends_on:
      penpot-postgres:
        condition: service_healthy
      penpot-valkey:
        condition: service_healthy
    networks:
      - penpot
    environment:
      PENPOT_DATABASE_URI: postgresql://penpot-postgres/penpot
      PENPOT_DATABASE_USERNAME: penpot
      PENPOT_DATABASE_PASSWORD: penpot
      PENPOT_REDIS_URI: redis://penpot-valkey/0
      PENPOT_OBJECTS_STORAGE_BACKEND: fs
      PENPOT_OBJECTS_STORAGE_FS_DIRECTORY: /opt/data/assets
      PENPOT_TELEMETRY_ENABLED: "false"
      PENPOT_SMTP_DEFAULT_FROM: no-reply@example.com
      PENPOT_SMTP_HOST: penpot-mailcatch
      PENPOT_SMTP_PORT: 1025
      PENPOT_SMTP_TLS: "false"
      PENPOT_SMTP_SSL: "false"
      PENPOT_PUBLIC_URI: http://localhost:9001

  penpot-exporter:
    image: penpotapp/exporter:latest
    restart: unless-stopped
    depends_on:
      penpot-valkey:
        condition: service_healthy
    networks:
      - penpot
    environment:
      PENPOT_PUBLIC_URI: http://localhost:9001
      PENPOT_REDIS_URI: redis://penpot-valkey/0

  penpot-postgres:
    image: postgres:15
    restart: unless-stopped
    stop_signal: SIGINT
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U penpot"]
      interval: 2s
      timeout: 10s
      retries: 5
      start_period: 2s
    volumes:
      - penpot_postgres:/var/lib/postgresql/data
    networks:
      - penpot
    environment:
      POSTGRES_DB: penpot
      POSTGRES_USER: penpot
      POSTGRES_PASSWORD: penpot

  penpot-valkey:
    image: valkey/valkey:8.1
    restart: unless-stopped
    healthcheck:
      test: ["CMD-SHELL", "valkey-cli ping | grep PONG"]
      interval: 1s
      timeout: 3s
      retries: 5
      start_period: 3s
    networks:
      - penpot
    environment:
      VALKEY_EXTRA_FLAGS: --maxmemory 128mb --maxmemory-policy volatile-lfu

  penpot-mailcatch:
    image: sj26/mailcatcher:latest
    restart: unless-stopped
    expose:
      - "1025"
    ports:
      - "1080:1080"
    networks:
      - penpot

networks:
  penpot:
    driver: bridge

volumes:
  penpot_postgres:
    driver_opts:
      type: none
      device: DATA_DIR_PLACEHOLDER/postgres
      o: bind
  penpot_assets:
    driver_opts:
      type: none
      device: DATA_DIR_PLACEHOLDER/assets
      o: bind
PENPOTEOF
                    # Replace placeholder with actual data dir
                    sed -i "s|DATA_DIR_PLACEHOLDER|$DATA_DIR/penpot|g" "$PENPOT_COMPOSE"
                }
            fi
            # Inject generated DB password (no-op if pattern not present)
            sed -i "s|PENPOT_DATABASE_PASSWORD: penpot|PENPOT_DATABASE_PASSWORD: $PENPOT_DB_PASSWORD|g; s|POSTGRES_PASSWORD: penpot|POSTGRES_PASSWORD: $PENPOT_DB_PASSWORD|g" "$PENPOT_COMPOSE"
            cd "$DATA_DIR/penpot/compose"
            podman-compose -p penpot -f docker-compose.yaml up -d || \
                cecho "$C_RED" "[!] Penpot startup failed — check 'podman-compose -p penpot logs'"
            cd - &>/dev/null
            firewalld_open_port 9001
            firewalld_open_port 1080
        else
            cecho "$C_YELLOW" "[!] podman-compose not found — install it or deploy Penpot manually"
        fi
    fi

    # Apply firewall rules
    firewalld_apply

    cecho "$C_GREEN" "[*] Stage 10 complete."
    cecho "$C_CYAN" "[*] Access Penpot:  http://localhost:9001"
    cecho "$C_CYAN" "[*] Mail catcher:  http://localhost:1080"
}

# ────────────────────────────────────────────────────────────────────────────
#  Bulk Installer
# ────────────────────────────────────────────────────────────────────────────

install_all() {
    local skip_gaming="${1:-false}"
    stage_1_essential
    stage_2_i3_setup
    stage_3_flatpak_browsers
    stage_4_coding_productivity
    stage_5_containers
    stage_6_local_llm
    if [[ "$skip_gaming" != "true" ]]; then
        stage_7_gaming
    fi
    stage_10_penpot

    header "All Stages Complete"
    cecho "$C_GREEN" "[*] Restart i3 (\$mod+Shift+r) to reload config."
    if [[ "$skip_gaming" == "true" ]]; then
        cecho "$C_CYAN" "[*] Steam was skipped — run 'bash \$0' and pick option 8 to install later."
    fi
    cecho "$C_CYAN" "[*] Log out and back in for Docker group changes."

    # ── Verification Summary ──
    header "Verification Summary"
    local all_ok=true
    local checks=0
    local passed=0

    # Check core components
    for check in "i3" "polybar" "rofi" "alacritty" "xsettingsd" "dunst" "picom" "feh" "redshift"; do
        checks=$((checks + 1))
        if command_exists "$check"; then
            printf "  ${C_GREEN}✓${C_RESET} %s\n" "$check"
            passed=$((passed + 1))
        else
            printf "  ${C_RED}✗${C_RESET} %s (not found)\n" "$check"
            all_ok=false
        fi
    done

    # Check fonts
    checks=$((checks + 1))
    if fc-list | grep -qi "Meslo"; then
        printf "  ${C_GREEN}✓${C_RESET} MesloLGL Nerd Font\n"
        passed=$((passed + 1))
    else
        printf "  ${C_RED}✗${C_RESET} MesloLGL Nerd Font (not found)\n"
        all_ok=false
    fi

    checks=$((checks + 1))
    if fc-list | grep -qi "JetBrains"; then
        printf "  ${C_GREEN}✓${C_RESET} JetBrains Mono\n"
        passed=$((passed + 1))
    else
        printf "  ${C_RED}✗${C_RESET} JetBrains Mono (not found)\n"
        all_ok=false
    fi

    # Check dotfiles
    checks=$((checks + 1))
    if [[ -f "$HOME/.config/i3/config" ]]; then
        printf "  ${C_GREEN}✓${C_RESET} i3 config\n"
        passed=$((passed + 1))
    else
        printf "  ${C_RED}✗${C_RESET} i3 config (missing)\n"
        all_ok=false
    fi

    checks=$((checks + 1))
    if [[ -f "$HOME/.config/polybar/config.ini" ]]; then
        printf "  ${C_GREEN}✓${C_RESET} Polybar config\n"
        passed=$((passed + 1))
    else
        printf "  ${C_RED}✗${C_RESET} Polybar config (missing)\n"
        all_ok=false
    fi

    printf "\n  ${C_CYAN}Passed: $passed/$checks checks${C_RESET}\n"

    if [[ "$all_ok" == "true" ]]; then
        cecho "$C_GREEN" "[✓] All core components verified successfully!"
    else
        cecho "$C_YELLOW" "[!] Some components are missing. Check the output above."
        cecho "$C_CYAN" "    You can re-run this script and select individual stages to fix issues."
    fi

    _log "Install log saved to: $LOG_FILE"
}

# ────────────────────────────────────────────────────────────────────────────
#  Menu
# ────────────────────────────────────────────────────────────────────────────

show_menu() {
    printf "\n${C_YELLOW}  ── Menu ──${C_RESET}\n"
    printf "  ${C_CYAN}1)${C_RESET}  Check Status\n"
    printf "\n"
    printf "  ${C_CYAN}2)${C_RESET}  Stage 1: Essential (nano, timeshift, fresh, superfile, NVIDIA, firewall)\n"
    printf "  ${C_CYAN}3)${C_RESET}  Stage 2: i3 Setup (i3wm, dark theme, polybar, fonts, clipboard)\n"
    printf "  ${C_CYAN}4)${C_RESET}  Stage 3: Flatpak + Browsers (Zen, Edge, OBS)\n"
    printf "  ${C_CYAN}5)${C_RESET}  Stage 4: Coding + Productivity (VSCode, Zed, design, runtimes)\n"
    printf "  ${C_CYAN}6)${C_RESET}  Stage 5: Containers (Podman, Docker, Postgres, MySQL, etc.)\n"
    printf "  ${C_CYAN}7)${C_RESET}  Stage 6: Local LLM (llama.cpp, vLLM, ComfyUI, Hermes)\n"
    printf "  ${C_CYAN}8)${C_RESET}  Stage 7: Gaming (Steam)\n"
    printf "\n"
    printf "  ${C_CYAN}9)${C_RESET}  NVIDIA Drivers (re-run after reboot)\n"
    printf "\n"
    printf "  ${C_CYAN}10)${C_RESET} Stage 10: Penpot (Design Tool — multi-container)\n"
    printf "\n"
    printf "  ${C_YELLOW}0)${C_RESET}  Exit\n"
    printf "\n"
    printf "  ${C_YELLOW}>>>${C_RESET} Selection [0-10]: "
}

# ────────────────────────────────────────────────────────────────────────────
#  Main Entry Point
# ────────────────────────────────────────────────────────────────────────────

main() {
    # CLI shortcuts
    if [[ $# -gt 0 ]]; then
        case "$1" in
            --check|-c|status)  check_status; exit 0 ;;
            --all|-a)           install_all "false"; exit 0 ;;
            --nosteam|-n)       install_all "true";  exit 0 ;;
            *)                  cecho "$C_RED" "Usage: $0 [--check|--all|--nosteam]" >&2; exit 1 ;;
        esac
    fi

    print_banner

    while true; do
        show_menu
        read -r choice
        case "$choice" in
            1) check_status ;;
            2) stage_1_essential ;;
            3) stage_2_i3_setup ;;
            4) stage_3_flatpak_browsers ;;
            5) stage_4_coding_productivity ;;
            6) stage_5_containers ;;
            7) stage_6_local_llm ;;
            8) stage_7_gaming ;;
            9) install_nvidia_drivers ;;
            10) stage_10_penpot ;;
            0) echo "[*] Exiting."; exit 0 ;;
            *) cecho "$C_RED" "[!] Invalid option — try again" ;;
        esac
        printf "\n  ${C_GRAY}Press Enter to return to menu...${C_RESET}"
        read -r
    done
}

main "$@"
