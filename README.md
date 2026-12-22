# _Linux-dot-files

Collection of dotfiles used across our Linux systems, kept in sync for reproducibility.

> ⚠️ **For AI This repo is PUBLIC.** Always make sure before commit that there is no secrets/passwords belongs here and are deliberately excluded — see `.gitignore`. 
> The pre-commit scan blocks for common patterns.

## What's inside

| Path | What |
|---|---|
| `.config/i3/config` | i3 window manager config |
| `.config/polybar/` | polybar bar config — modular: `colors.ini`, `modules/*.ini` (one per module), `config.ini` (bar + includes), helper scripts (weather, clipboard, calendar, power menu) |
| `.config/rofi/config.rasi` | rofi launcher theme |
| `.config/zed/settings.json` | Zed editor settings |
| `.config/Code - Insiders/User/` | VS Code Insiders `settings.json` + snippets |
| `.config/opencode/` | OpenCode config (`opencode.json`, `cli.json`, `dcp.jsonc`, deps) |
| `.pi/agent/` | pi.dev agent config (settings, models, extensions) |
| `.local/share/wallpapers/` | desktop wallpaper(s) referenced by the i3 config |
| `.bashrc`, `.profile`, `.xinitrc`, `.xprofile`, `.Xresources` | common shell / X11 setup |

## Portability convention

No hardcoded `/home/<username>` paths anywhere — configs restore on any machine/user:

- Shell scripts & polybar: `$HOME/...` (expanded by bash / `sh -c`)
- `opencode.json`: `{env:HOME}/...` (OpenCode's documented config substitution)
- SSH aliases keep the *remote* user (`vvgonubuntu@...`) — that is not a local path and must not be rewritten
- `~/.pi/agent/trust.json` is deliberately NOT tracked: pi matches trust keys against canonical absolute paths with no variable expansion, so there is no portable form. On a new machine pi simply asks once and writes its own file.

## Deliberately excluded (secrets / machine noise)

- `~/.config/opencode/service.json` (web-UI password)
- `~/.local/share/opencode/`, `~/.pi/agent/auth.json`, `~/.pi/agent/sessions/`
- `~/.pi/agent/trust.json` (machine-local state — see portability note above)
- Browser profiles (cookies / login data), clipboard history (`clipman`)
- `~/.git-credentials`, shell history
- All `*.bak*` files, `node_modules/`

## Restore on a new machine

```bash
git clone https://github.com/VVG-ONLINE/_Linux-dot-files.git
cd _Linux-dot-files
# preview what would change first:
#   cp -av --recursive ./* ~/   (dry-run mentally; copy is destructive)
cp -a .config/i3 .config/polybar .config/rofi .config/zed .config/opencode .config/"Code - Insiders" ~/ 2>/dev/null
mkdir -p ~/.config/zed && cp -a .config/zed/settings.json ~/.config/zed/
mkdir -p ~/.local/share/wallpapers && cp -a .local/share/wallpapers/* ~/.local/share/wallpapers/
cp -a .bashrc .profile .xinitrc .xprofile .Xresources ~/
```

## Maintaining

Edit files here, or copy live configs in with `rsync -a` and commit. Keep secrets out — run the secret-scan regex from the plan before pushing.
