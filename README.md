# Linux Dotfiles — VVG ONLINE

Two self-contained desktop rices, one repo. Each directory is an independent
[GNU stow](https://www.gnu.org/software/stow/) package you can deploy on its own:

| Package | Stack | Status |
| :--- | :--- | :--- |
| [`i3wm-x11/`](i3wm-x11/) | i3wm + Polybar + X11 (legacy rice) | Maintained for X11 machines |
| [`swaywm-wayland/`](swaywm-wayland/) | sway + waybar + Wayland (current rice) | Primary, daily driver |

## Repository layout

```
.
├── i3wm-x11/                  # X11 rice: i3wm, polybar, rofi, qt theming, bootstrap
│   ├── .config/               # i3, polybar, rofi, qt5ct/qt6ct, editors
│   ├── scripts/               # setup-i3wm.sh, toggle-monitor.sh
│   ├── bootstrap.sh           # path-portability bootstrap (Qt configs etc.)
│   └── ...                    # .bashrc, .xinitrc, .Xresources, Makefile, requirements.txt
├── swaywm-wayland/            # Wayland rice: sway, waybar, dunst, rofi
│   ├── .config/
│   │   ├── sway/              # config, clipboard-history.sh, display-setup.sh
│   │   ├── waybar/            # config, style.css, assets/logo.png (VVG logo chip)
│   │   ├── dunst/             # dunstrc
│   │   ├── rofi/              # config.rasi (system solarized theme one-liner)
│   │   └── polybar/           # weather.sh, clipboard-preview.sh (waybar custom modules call these)
│   └── _shell-scripts/
│       └── _swaywm-wayland-setup-utility.sh
├── README.md
└── LICENSE
```

## Deployment

Each package stows independently from the repo root:

```bash
# Wayland rice (sway + waybar)
stow swaywm-wayland

# or the legacy X11 rice
stow i3wm-x11
```

`-R` / restow as usual for redeploys. Each package carries its own
`.stow-local-ignore` so helper scripts and build files are never symlinked
into `$HOME`.

### Wayland package details

- **sway** — VVG ONLINE dark theme: 2px `#ffdd33` accent border on focused
  windows, no titlebars; `Mod+Shift+Y` exits via swaynag; media keys bound.
- **waybar** — polybar-parity layout: logo launcher chip (VVG SVG rendered to
  PNG, drawn via GTK CSS `background-image` because waybar's Pango markup
  rejects `<img>`), square workspace tiles, contiguous segment ramp modules
  (weather → net → cpu → memory → volume → clock → clipboard → power).
- **rofi** — intentionally pinned to the system solarized theme
  (`@theme "/usr/share/rofi/themes/solarized.rasi"`). Custom `.rasi` themes
  fail on rofi 1.7.x (no CSS shorthand such as `border-bottom`, no `rgba()`
  in some contexts). Do not "improve" it.
- **Fonts** — `IBM Plex Mono` primary with `MesloLGL Nerd Font Mono` as
  fallback so nerd-font glyphs (󰔛 󰍛 󰕾) still render.
- The waybar `network`, `weather` and `clipboard` custom modules shell out to
  helpers in `.config/polybar/` (`weather.sh`, `clipboard-preview.sh`); keep
  those two scripts when pruning.

### One-shot setup

`swaywm-wayland/_shell-scripts/_swaywm-wayland-setup-utility.sh` deploys the
full Wayland rice (packages above plus VVG design tokens) on a fresh Debian
box:

```bash
bash _swaywm-wayland-setup-utility.sh          # install + deploy
bash _swaywm-wayland-setup-utility.sh --remove # undo
```

The legacy X11 rice has its own bootstrap: `i3wm-x11/bootstrap.sh` and
`i3wm-x11/scripts/setup-i3wm.sh`.

## Reference environment

- Debian 12 bookworm (upgrade path to 13 trixie documented separately)
- sway 1.7, waybar (Pango markup, no `<img>`), rofi 1.7.5, dunst 1.9
- Intel HD 4000 (Ivy Bridge), LVDS-1 1366x768

## Theming source of truth

VVG ONLINE design tokens live in the company docs repo
(`_vvg-online/_internal/_docs/_ai-instructions-files/_DESIGN.md`):
accent `#ffdd33`, bg-dark `#0a0a0a`, card `#1a1a1a`, body `#2d3032`,
`border-radius: 0` everywhere, IBM Plex Mono.