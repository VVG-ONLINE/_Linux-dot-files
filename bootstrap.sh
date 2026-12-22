#!/usr/bin/env bash
# ────────────────────────────────────────────────────────────────────────────
#  bootstrap.sh — post-clone fixups for machine-specific absolute paths
#
#  qt5ct/qt6ct do not expand ~ in color_scheme_path, so the committed
#  configs contain one user's absolute home path. Run this after deploying
#  the dotfiles on any machine to re-point them at the current user's $HOME.
#
#  Usage:  ./bootstrap.sh
# ────────────────────────────────────────────────────────────────────────────
set -euo pipefail

fix_color_scheme() {
    local conf="$1" scheme="$2"
    if [[ ! -f "$conf" ]]; then
        echo "skip: $conf not found"
        return 0
    fi
    sed -i "s|^color_scheme_path=.*|color_scheme_path=$scheme|" "$conf"
    echo "fixed: $conf -> $scheme"
}

fix_color_scheme "$HOME/.config/qt5ct/qt5ct.conf" "$HOME/.config/qt5ct/colors/orchis-dark.ini"
fix_color_scheme "$HOME/.config/qt6ct/qt6ct.conf" "$HOME/.config/qt6ct/colors/orchis-dark.conf"

echo "Done. Restart Qt apps (or log out/in) to apply."