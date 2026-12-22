#!/usr/bin/env bash
# ────────────────────────────────────────────────────────────────────────────
#  bootstrap.sh — post-clone fixups and dependency verification
#
#  1. Verifies essential tools are installed.
#  2. Fixes machine-specific absolute paths in Qt configs.
#
#  Usage:  ./bootstrap.sh
# ────────────────────────────────────────────────────────────────────────────
set -euo pipefail

# --- Configuration ---
REQUIRED_TOOLS=("pyfiglet" "stow" "polybar" "rofi")

# --- Functions ---

check_dependencies() {
    echo "🔍 Checking dependencies..."
    local missing=0
    for tool in "${REQUIRED_TOOLS[@]}"; do
        if ! command -v "$tool" >/dev/null 2>&1; then
            echo "  [!] WARNING: '$tool' is not installed. Some features may not work."
            missing=$((missing + 1))
        else
            echo "  [✓] '$tool' is installed."
        fi
    done

    if [[ $missing -gt 0 ]]; then
        echo "----------------------------------------------------------------"
        echo "Please install missing tools listed above (see requirements.txt)."
        echo "----------------------------------------------------------------"
    fi
}

fix_color_scheme() {
    local conf="$1" scheme="$2"
    if [[ ! -e "$conf" ]]; then
        echo "skip: $conf not found"
        return 0
    fi
    # If $conf is a symlink (e.g. into a dotfiles repo), edit the real
    # target instead of letting sed -i replace the symlink with a plain file.
    if [[ -L "$conf" ]]; then
        local target
        target="$(readlink -f "$conf")"
        sed -i "s|^color_scheme_path=.*|color_scheme_path=$scheme|" "$target"
        echo "fixed (via symlink): $conf -> $target"
    else
        sed -i "s|^color_scheme_path=.*|color_scheme_path=$scheme|" "$conf"
        echo "fixed: $conf -> $scheme"
    fi
}

# --- Main Execution ---

echo "🚀 Starting bootstrap process..."

check_dependencies

echo "🎨 Fixing Qt color scheme paths..."
fix_color_scheme "$HOME/.config/qt5ct/qt5ct.conf" "$HOME/.config/qt5ct/colors/orchis-dark.ini"
fix_color_scheme "$HOME/.config/qt6ct/qt6ct.conf" "$HOME/.config/qt6ct/colors/orchis-dark.conf"

echo "✅ Done. Restart Qt apps (or log out/in) to apply changes."
