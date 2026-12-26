# 🛠️ my-env — Personal Dotfiles & System Config

Personal configuration for **Arch Linux · Omarchy · Zsh · Powerlevel10k · Fcitx5 + OpenBangla Keyboard**.

Designed as a single center point so setting up a new machine is just cloning this repo and running `./install.sh`.

---

## 🚀 Quick Setup (New Machine / Fresh Omarchy Reinstall)

```bash
git clone https://github.com/shrobin13/my-env.git ~/Work/my-config
cd ~/Work/my-config
./install.sh --install-deps
```

### Options:
- **`./install.sh`** (default): Symlinks configs into `~` (edits stay tracked in git), prompts to install missing pacman/AUR packages (including `openbangla-keyboard-fcitx-git`), clones external plugins & git themes, builds `hypr-zoom-pan` and `chgh`, and enables/reloads `omarchy-fcitx5.service`.
- **`./install.sh --copy`**: Copies files directly into `~` instead of symlinking.
- **`./install.sh --install-deps`**: Automatically installs all missing Arch + required AUR packages without prompting.
- **`./install.sh --skip-deps`**: Checks dependencies only; never runs `pacman` or `yay`.
- **`./install.sh --install-all-aur`**: Also installs all extra AUR apps listed in [`packages/aur.txt`](packages/aur.txt).
- **`./install.sh --skip-clones`**: Skips cloning external git plugins and Omarchy themes.

---

## 📂 Repository Structure & Managed Configurations

```text
my-config/
├── shell/     # Zsh, Powerlevel10k, XCompose, and completions (~/)
├── config/    # XDG configurations (~/.config/)
├── bin/       # User executables (~/.local/bin/)
├── tools/     # Built tools & native plugins (chgh, hypr-zoom-pan)
├── packages/  # Extra AUR package manifest (aur.txt)
├── docs/      # Setup guides & reference docs
└── install.sh # Automated symlink/copy installer
```

### Shell (`~/`)
| Source | Destination | Purpose |
| :--- | :--- | :--- |
| [`shell/.zshrc`](shell/.zshrc) | `~/.zshrc` | Zsh configuration (Zinit, plugins, aliases, prompt) |
| [`shell/.p10k.zsh`](shell/.p10k.zsh) | `~/.p10k.zsh` | Powerlevel10k theme configuration |
| [`shell/.XCompose`](shell/.XCompose) | `~/.XCompose` | Custom Compose key sequences |
| [`shell/zfunc/_download`](shell/zfunc/_download) | `~/.zfunc/_download` | Autoloaded Zsh completions for `download` |

### Desktop, Input & App Configs (`~/.config/`)
- **Hyprland & Omarchy**: `config/hypr/`, `config/omarchy/shell.json`, `config/omarchy/branding/about.txt`, `config/omarchy/defaults/{agent,dictation}`, `config/omarchy/hooks/theme-set.d/10-owe-sync`, `config/omarchy/themes/{aether,the-flower}`
- **Active in-repo Omarchy plugins**:
  - `io.github.shrobin13.global-window-tree`
  - `sheikh-robin.notification-center`
  - `sheikh-robin.system-stats`
- **External Omarchy plugins (auto-cloned by `install.sh`)**:
  - `io.github.charismapribadi.sticky-notes` (`https://github.com/shrobin13/omarchy-pribadi-notes`, CLI linked to `~/.local/bin/omarchy-sticky-notes`)
- **External Omarchy themes (auto-cloned by `install.sh`)**:
  - `abyssal-cartographer`, `blackgold`, `mechanoonna`, `whitegold`, `yuletide`
- **Input method (Fcitx5 + OpenBangla Keyboard)**:
  - `config/fcitx5/{config,profile}` and `config/fcitx5/conf/{classicui,clipboard,notifications,pinyin,quickphrase,wayland,xcb}.conf` (excluding auto-generated `cached_layouts`)
  - `config/OpenBangla/Keyboard.conf` (`Avro Phonetic`)
  - `config/autostart/org.fcitx.Fcitx5.desktop` (`Hidden=true` so `omarchy-fcitx5.service` supervises Fcitx5 cleanly)
- **Terminals & Shell UX**: `config/kitty/kitty.conf`, `config/alacritty/alacritty.toml`, `config/foot/foot.ini`, `config/ghostty/config`, `config/tmux/tmux.conf`, `config/herdr/config.toml`, `config/starship.toml`, `config/btop/btop.conf`
- **Dev & System**: `config/git/common.conf`, `config/chgh/profiles.example.json`, `config/mise/config.toml`, `config/nvim/lazyvim.json`, `config/opencode/{cli.json,opencode.json,tui.jsonc}`, `config/superwhisper/preferences.json`, `config/qimgv/qimgv-gtk.conf`, `config/wireplumber/wireplumber.conf.d/*.conf`, `config/xdg-desktop-portal/hyprland-portals.conf`, `config/environment.d/omarchy-firefox-wayland.conf`, `config/chrome-flags.conf`, `config/chromium-flags.conf`, `config/code-flags.conf`, `config/microsoft-edge-stable-flags.conf`, `config/mimeapps.list`, `config/hyprland-mimeapps.list`, `config/xdg-terminals.list`, `config/user-dirs.dirs`

### Deliberately Excluded (Personal Identity, Secrets, Caches & Local State)
- `~/.config/git/config` (local `[user]` name/email; includes tracked `config/git/common.conf` so `chgh` never dirties the repo)
- `~/.config/chgh/profiles.json` (local `0600` account list; seeded from `profiles.example.json`)
- `~/.XCompose.local` (personal Compose shortcuts included by `shell/.XCompose`)
- `~/.config/omarchy-todoist/` (API token)
- `~/.config/opencode/service.json` (local password)
- `~/.config/superwhisper/cloud-credentials.json`, `cloud-device-id`, `cloud-usage.json`, `*.bak`
- `~/.config/fcitx5/conf/cached_layouts` (auto-generated cache)
- `~/.config/gh/` and `~/.ssh/` (managed via `gh auth login` / `chgh`)
- Browser profiles, IDE/chat caches, and backups

---

## 🇧🇩 OpenBangla Keyboard + Fcitx5 Setup

`install.sh` automatically sets up Bengali typing with **Avro Phonetic**:
1. Ensures `fcitx5`, `fcitx5-gtk`, `fcitx5-qt`, `noto-fonts` (provides `Noto Sans/Serif Bengali`), `qt5-base`, and `qt5-svg` are installed via `pacman`.
2. Installs `openbangla-keyboard-fcitx-git` from the AUR via `yay`.
3. Links `~/.config/fcitx5/` (with `keyboard-us` and `openbangla` as `DefaultIM`), `~/.config/OpenBangla/Keyboard.conf` (`Avro Phonetic`), and `~/.config/autostart/org.fcitx.Fcitx5.desktop` (`Hidden=true`).
4. Writes `~/.config/environment.d/10-fcitx.conf` only on non-Omarchy setups (Omarchy already provides `/usr/share/omarchy/default/environment.d/10-omarchy-fcitx.conf`).
5. Enables and starts/reloads `omarchy-fcitx5.service` (`SUPER + I` cycles input languages in Omarchy).

---

## 🧰 Binaries & Built Tools

| Source | Destination | Purpose |
| :--- | :--- | :--- |
| [`bin/download`](bin/download) | `~/.local/bin/download` | `yt-dlp` frontend CLI utility |
| [`bin/hypr-zoom`](bin/hypr-zoom) | `~/.local/bin/hypr-zoom` | Screen zoom CLI (`in`, `out`, `reset`, `set`, `status`, `enable`, `kill`) |
| [`bin/hypr-zoom-load`](bin/hypr-zoom-load) | `~/.local/bin/hypr-zoom-load` | Detached startup loader for `hypr-zoom-pan` with `flock` and crash-loop sentinel |
| [`bin/hypr-zoom-rebuild`](bin/hypr-zoom-rebuild) | `~/.local/bin/hypr-zoom-rebuild` | Rebuild `hypr-zoom-pan` against installed Hyprland headers and reload |
| [`bin/hypr-zoom-uninstall`](bin/hypr-zoom-uninstall) | `~/.local/bin/hypr-zoom-uninstall` | Cleanly unload and uninstall `hypr-zoom-pan` and its helpers |
| [`tools/hypr-zoom-pan/`](tools/hypr-zoom-pan/) | `~/.local/src/hypr-zoom-pan/` | C++ Hyprland plugin for scroll-to-zoom and click-and-drag panning |
| [`tools/chgh/`](tools/chgh/) | `~/.local/bin/chgh` | GitHub account switcher TUI |

---

## 🔍 Hyprland Screen Zoom & Pan (`hypr-zoom-pan`)

In-process scroll-to-zoom and click-and-drag panning for Hyprland 0.57.2+, with automatic fallback to native `cursor:zoom_factor` via `hypr-zoom`.

- **Detached startup loader (`hypr-zoom-load`)**: Launches once on `hyprland.start`, acquires an `flock`, checks `hypr-zoom-pan.so` matches the running Hyprland commit hash, and loads via `timeout 5 hyprctl plugin load`.
- **Crash-loop sentinel**: Writes `$XDG_RUNTIME_DIR/hypr-zoom-pan.sentinel` before loading and removes it only after both `plugin load` and `hyprctl zoom_pan status` succeed. Clear with `hypr-zoom enable` or `hypr-zoom-rebuild`.
