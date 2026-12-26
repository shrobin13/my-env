#!/usr/bin/env bash
# ╔══════════════════════════════════════════════════════════════════════════╗
# ║   my-config  —  Automated System Config & Dotfiles Installer             ║
# ║   Omarchy / Arch Linux Setup (incl. OpenBangla + Fcitx5)                 ║
# ╚══════════════════════════════════════════════════════════════════════════╝

set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_DIR="$HOME/.config-backups/$(date '+%Y%m%d_%H%M%S')"
MODE="symlink"
DEPS_MODE="prompt" # prompt | install | skip
INSTALL_ALL_AUR=0
SKIP_CLONES=0

# Include user and mise shim paths so tools installed outside pacman are detected.
for _extra_path in "$HOME/.local/bin" "$HOME/.local/share/mise/shims"; do
  if [[ -d "$_extra_path" && ":$PATH:" != *":$_extra_path:"* ]]; then
    PATH="$_extra_path:$PATH"
  fi
done
unset _extra_path
export PATH

# Color helpers
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

info()  { echo -e "${CYAN}ℹ️  $*${NC}"; }
ok()    { echo -e "${GREEN}✔  $*${NC}"; }
warn()  { echo -e "${YELLOW}⚠️  $*${NC}"; }
error() { echo -e "${RED}❌  $*${NC}" >&2; }
bold()  { echo -e "${BOLD}$*${NC}"; }

# Parse arguments
for arg in "$@"; do
  case "$arg" in
    --copy|-c)        MODE="copy" ;;
    --symlink|-s)     MODE="symlink" ;;
    --install-deps)   DEPS_MODE="install" ;;
    --skip-deps)      DEPS_MODE="skip" ;;
    --install-all-aur) INSTALL_ALL_AUR=1 ;;
    --skip-clones)    SKIP_CLONES=1 ;;
    --help|-h)
      echo "Usage: ./install.sh [options]"
      echo "Options:"
      echo "  -s, --symlink      Symlink config files into ~ (default: edits stay in git)"
      echo "  -c, --copy         Copy config files into ~"
      echo "  --install-deps     Automatically install missing Arch/AUR packages"
      echo "  --skip-deps        Check dependencies only; never prompt or run pacman/yay"
      echo "  --install-all-aur  Also install all extra AUR apps listed in packages/aur.txt"
      echo "  --skip-clones      Skip cloning external git plugins and themes"
      echo "  -h, --help         Show this help"
      exit 0
      ;;
    *)
      error "Unknown option: $arg (use --help for usage)"
      exit 1
      ;;
  esac
done

bold "\n🚀 Installing my-config ($MODE mode) from: $DOTFILES_DIR\n"

# 1. Check required, build, input-method, and recommended dependencies
# Format: "check_type:target:description:pacman-package"
#   check_type = cmd | pkg
PACKAGES=(
  # Core shell & CLI tools
  "cmd:zsh:Shell:zsh"
  "cmd:git:Version control (zinit & dotfiles):git"
  "cmd:git-lfs:Git LFS (required by config/git/common.conf):git-lfs"
  "cmd:gh:GitHub CLI (git credential helper & chgh):github-cli"
  "cmd:jq:JSON processor (hypr-zoom):jq"
  "cmd:python3:Python (plugin helpers & hypr-zoom-uninstall):python"
  "cmd:flock:File locking (hypr-zoom & loader):util-linux"
  "cmd:socat:IPC socket helper (10-owe-sync hook):socat"
  "cmd:fzf:Fuzzy finder:fzf"
  "cmd:bat:Syntax cat:bat"
  "cmd:eza:Modern ls:eza"
  "cmd:fd:Fast find:fd"
  "cmd:rg:Ripgrep:ripgrep"
  "cmd:zoxide:Smart cd:zoxide"
  "cmd:starship:Prompt (starship.toml):starship"
  "cmd:tmux:Terminal multiplexer:tmux"
  "cmd:mise:Runtime manager:mise"
  "cmd:fastfetch:System info:fastfetch"
  "cmd:vivid:LS_COLORS generator:vivid"
  "cmd:btop:System monitor:btop"
  # Default desktop apps referenced in config
  "cmd:kitty:Default terminal:kitty"
  "cmd:foot:Foot terminal:foot"
  "cmd:nvim:Default editor:neovim"
  "cmd:wl-paste:Clipboard helper (download --clipboard):wl-clipboard"
  "cmd:notify-send:Desktop notifications:libnotify"
  # Input method (Fcitx5 + Bengali fonts + OpenBangla deps)
  "cmd:fcitx5:Input method framework:fcitx5"
  "pkg:fcitx5-gtk:Fcitx5 GTK IM module:fcitx5-gtk"
  "pkg:fcitx5-qt:Fcitx5 Qt IM module:fcitx5-qt"
  "pkg:noto-fonts:Noto fonts (includes Noto Sans/Serif Bengali):noto-fonts"
  "pkg:qt5-base:Qt5 base (OpenBangla GUI dependency):qt5-base"
  "pkg:qt5-svg:Qt5 SVG (OpenBangla GUI dependency):qt5-svg"
  # Media downloader dependencies
  "cmd:yt-dlp:Media downloader:yt-dlp"
  "cmd:ffmpeg:Audio/video converter:ffmpeg"
  # Build prerequisites (hypr-zoom-pan & chgh)
  "cmd:cmake:CMake (builds hypr-zoom-pan):cmake"
  "cmd:pkg-config:pkgconf (builds hypr-zoom-pan):pkgconf"
  "cmd:g++:C++ compiler (builds hypr-zoom-pan):gcc"
  "cmd:make:Make (builds chgh):make"
  "cmd:go:Go compiler (builds chgh):go"
)

# Required AUR packages installed automatically when possible
AUR_PACKAGES=(
  "openbangla-keyboard-fcitx-git"
)

is_pkg_installed() {
  local pkg="$1"
  command -v pacman >/dev/null 2>&1 && pacman -Q "$pkg" >/dev/null 2>&1
}

check_packages() {
  MISSING_PKGS=()
  local entry kind target desc pkg seen=""
  for entry in "${PACKAGES[@]}"; do
    IFS=":" read -r kind target desc pkg <<< "$entry"
    local found=0
    if [[ "$kind" == "cmd" ]]; then
      command -v "$target" >/dev/null 2>&1 && found=1
    else
      is_pkg_installed "$target" && found=1
    fi
    if (( found )); then
      echo -e "  ${GREEN}✔${NC}  ${BOLD}${target}${NC} (${desc})"
    else
      echo -e "  ${YELLOW}⚠️${NC}  ${BOLD}${target}${NC} (${desc}) - ${YELLOW}not installed${NC}"
      if [[ " $seen " != *" $pkg "* ]]; then
        MISSING_PKGS+=("$pkg")
        seen="$seen $pkg"
      fi
    fi
  done
}

check_aur_packages() {
  MISSING_AUR_PKGS=()
  local pkg
  for pkg in "${AUR_PACKAGES[@]}"; do
    if is_pkg_installed "$pkg"; then
      echo -e "  ${GREEN}✔${NC}  ${BOLD}${pkg}${NC} (AUR — OpenBangla Keyboard for Fcitx5)"
    else
      echo -e "  ${YELLOW}⚠️${NC}  ${BOLD}${pkg}${NC} (AUR — OpenBangla Keyboard for Fcitx5) - ${YELLOW}not installed${NC}"
      MISSING_AUR_PKGS+=("$pkg")
    fi
  done
}

bold "🔍 Checking system dependencies...\n"
check_packages
check_aur_packages

if (( ${#MISSING_PKGS[@]} > 0 )); then
  echo ""
  if [[ "$DEPS_MODE" == "skip" ]]; then
    info "Skipping dependency installation (--skip-deps)."
  elif command -v pacman >/dev/null 2>&1; then
    if [[ "$DEPS_MODE" == "install" ]]; then
      info "Installing missing packages: ${MISSING_PKGS[*]}"
      sudo pacman -S --needed --noconfirm "${MISSING_PKGS[@]}"
      bold "\n🔍 Re-checking dependencies...\n"
      check_packages
    elif [[ -t 0 ]]; then
      read -r -p "📦 Install missing packages now with pacman (${MISSING_PKGS[*]})? [Y/n]: " _ans
      if [[ -z "$_ans" || "$_ans" =~ ^[Yy]$ ]]; then
        sudo pacman -S --needed "${MISSING_PKGS[@]}"
        bold "\n🔍 Re-checking dependencies...\n"
        check_packages
      fi
      unset _ans
    fi
  fi

  if (( ${#MISSING_PKGS[@]} > 0 )); then
    bold "\n📦 To install remaining missing packages, run:"
    echo -e "   ${CYAN}sudo pacman -S --needed ${MISSING_PKGS[*]}${NC}\n"
  fi
fi

# Install OpenBangla Keyboard (and optionally all extra AUR packages) via yay
if [[ "$DEPS_MODE" != "skip" ]] && command -v yay >/dev/null 2>&1; then
  if (( ${#MISSING_AUR_PKGS[@]} > 0 )); then
    echo ""
    if [[ "$DEPS_MODE" == "install" ]]; then
      info "Installing missing AUR packages with yay: ${MISSING_AUR_PKGS[*]}"
      yay -S --needed --noconfirm "${MISSING_AUR_PKGS[@]}"
      check_aur_packages
    elif [[ -t 0 ]]; then
      read -r -p "📦 Install OpenBangla Keyboard (AUR: ${MISSING_AUR_PKGS[*]}) now with yay? [Y/n]: " _ans
      if [[ -z "$_ans" || "$_ans" =~ ^[Yy]$ ]]; then
        yay -S --needed "${MISSING_AUR_PKGS[@]}"
        check_aur_packages
      fi
      unset _ans
    fi
  fi

  if (( INSTALL_ALL_AUR )) && [[ -f "$DOTFILES_DIR/packages/aur.txt" ]]; then
    _all_aur=()
    while IFS= read -r _pkg || [[ -n "$_pkg" ]]; do
      [[ -z "$_pkg" || "$_pkg" == \#* ]] && continue
      _all_aur+=("$_pkg")
    done < "$DOTFILES_DIR/packages/aur.txt"
    if (( ${#_all_aur[@]} > 0 )); then
      info "Installing all AUR packages from packages/aur.txt..."
      if [[ "$DEPS_MODE" == "install" ]]; then
        yay -S --needed --noconfirm "${_all_aur[@]}"
      else
        yay -S --needed "${_all_aur[@]}"
      fi
    fi
    unset _all_aur _pkg
  fi
elif (( ${#MISSING_AUR_PKGS[@]} > 0 )); then
  bold "\n📦 To install OpenBangla Keyboard (AUR), run:"
  echo -e "   ${CYAN}yay -S --needed ${MISSING_AUR_PKGS[*]}${NC}\n"
  if ! command -v yay >/dev/null 2>&1; then
    warn "yay is not installed; install yay first to install ${MISSING_AUR_PKGS[*]}."
  fi
fi

if (( ${#MISSING_PKGS[@]} == 0 && ${#MISSING_AUR_PKGS[@]} == 0 )); then
  ok "\nAll dependencies are installed!\n"
fi

# Warn specifically if git-lfs is missing because config/git/common.conf sets required = true
if ! command -v git-lfs >/dev/null 2>&1; then
  warn "git-lfs is not installed, and config/git/common.conf enables '[filter \"lfs\"] required = true'."
fi

# Ensure base target directories exist
mkdir -p \
  "$HOME/.local/bin" \
  "$HOME/.local/src" \
  "$HOME/.zfunc" \
  "$HOME/.local/state/zsh" \
  "$HOME/.config/alacritty" \
  "$HOME/.config/autostart" \
  "$HOME/.config/btop" \
  "$HOME/.config/chgh" \
  "$HOME/.config/environment.d" \
  "$HOME/.config/fcitx5/conf" \
  "$HOME/.config/foot" \
  "$HOME/.config/ghostty" \
  "$HOME/.config/git" \
  "$HOME/.config/herdr" \
  "$HOME/.config/kitty" \
  "$HOME/.config/mise" \
  "$HOME/.config/nvim" \
  "$HOME/.config/OpenBangla" \
  "$HOME/.config/opencode" \
  "$HOME/.config/qimgv" \
  "$HOME/.config/superwhisper" \
  "$HOME/.config/tmux" \
  "$HOME/.config/wireplumber/wireplumber.conf.d" \
  "$HOME/.config/xdg-desktop-portal" \
  "$HOME/.config/omarchy/branding" \
  "$HOME/.config/omarchy/defaults" \
  "$HOME/.config/omarchy/hooks/theme-set.d" \
  "$HOME/.config/omarchy/plugins" \
  "$HOME/.config/omarchy/themes"

backup_file() {
  local target="$1"
  local src="$2"
  local resolved_target="" resolved_src=""
  if [[ -e "$target" || -L "$target" ]]; then
    resolved_target="$(readlink -f "$target" 2>/dev/null || true)"
    resolved_src="$(readlink -f "$src" 2>/dev/null || true)"
    # Skip backup if already symlinked to the exact source
    if [[ -L "$target" && -n "$resolved_target" && "$resolved_target" == "$resolved_src" ]]; then
      return 0
    fi
    # Remove broken symlinks without backing them up
    if [[ -L "$target" && ! -e "$target" ]]; then
      rm -f "$target"
      return 0
    fi
    local rel backup_dest
    if [[ "$target" == "$HOME/"* ]]; then
      rel="${target#"$HOME"/}"
    else
      rel="$(basename "$target")"
    fi
    backup_dest="$BACKUP_DIR/$rel"
    mkdir -p "$(dirname "$backup_dest")"
    cp -a "$target" "$backup_dest" 2>/dev/null || mv "$target" "$backup_dest"
    info "Backed up existing $rel -> $backup_dest"
  fi
}

install_item() {
  local src="$1"
  local dest="$2"

  if [[ ! -e "$src" ]]; then
    warn "Source missing, skipping: $src"
    return 0
  fi

  mkdir -p "$(dirname "$dest")"

  if [[ "$MODE" == "symlink" && -L "$dest" ]]; then
    local resolved_dest resolved_src
    resolved_dest="$(readlink -f "$dest" 2>/dev/null || true)"
    resolved_src="$(readlink -f "$src" 2>/dev/null || true)"
    if [[ -n "$resolved_dest" && "$resolved_dest" == "$resolved_src" ]]; then
      ok "Already linked: $dest -> $src"
      return 0
    fi
  fi

  backup_file "$dest" "$src"
  rm -rf "$dest"

  if [[ "$MODE" == "symlink" ]]; then
    ln -sfn "$src" "$dest"
    ok "Linked: $dest -> $src"
  else
    cp -a "$src" "$dest"
    ok "Copied: $src -> $dest"
  fi
}

# Remove stale symlinks from removed plugins/helpers
STALE_LINKS=(
  "$HOME/.config/omarchy/plugins/user.custom-bar"
  "$HOME/.config/omarchy/plugins/user.calendar-panel"
  "$HOME/.config/omarchy/plugins/user.notification-center"
  "$HOME/.config/omarchy/plugins/user.system-stats"
  "$HOME/.local/bin/toggle-bar-style"
  "$HOME/.local/bin/omarchy-pribadi-notes"
)
for stale in "${STALE_LINKS[@]}"; do
  if [[ -L "$stale" ]]; then
    resolved_stale="$(readlink -f "$stale" 2>/dev/null || true)"
    if [[ ! -e "$stale" || "$resolved_stale" == "$DOTFILES_DIR/"* ]]; then
      rm -f "$stale"
      info "Removed stale symlink: $stale"
    fi
  fi
done

# 2. Shell & prompt
SHELL_LINKS=(
  "shell/.zshrc:$HOME/.zshrc"
  "shell/.p10k.zsh:$HOME/.p10k.zsh"
  "shell/.XCompose:$HOME/.XCompose"
  "shell/zfunc/_download:$HOME/.zfunc/_download"
)

for entry in "${SHELL_LINKS[@]}"; do
  IFS=":" read -r rel_src dest <<< "$entry"
  install_item "$DOTFILES_DIR/$rel_src" "$dest"
done

# 3. XDG configs (per-file for dirs that hold caches or secrets)
CONFIG_LINKS=(
  "config/alacritty/alacritty.toml:$HOME/.config/alacritty/alacritty.toml"
  "config/autostart/org.fcitx.Fcitx5.desktop:$HOME/.config/autostart/org.fcitx.Fcitx5.desktop"
  "config/btop/btop.conf:$HOME/.config/btop/btop.conf"
  "config/chrome-flags.conf:$HOME/.config/chrome-flags.conf"
  "config/chromium-flags.conf:$HOME/.config/chromium-flags.conf"
  "config/code-flags.conf:$HOME/.config/code-flags.conf"
  "config/microsoft-edge-stable-flags.conf:$HOME/.config/microsoft-edge-stable-flags.conf"
  "config/environment.d/omarchy-firefox-wayland.conf:$HOME/.config/environment.d/omarchy-firefox-wayland.conf"
  "config/fcitx5/config:$HOME/.config/fcitx5/config"
  "config/fcitx5/profile:$HOME/.config/fcitx5/profile"
  "config/fcitx5/conf/classicui.conf:$HOME/.config/fcitx5/conf/classicui.conf"
  "config/fcitx5/conf/clipboard.conf:$HOME/.config/fcitx5/conf/clipboard.conf"
  "config/fcitx5/conf/notifications.conf:$HOME/.config/fcitx5/conf/notifications.conf"
  "config/fcitx5/conf/pinyin.conf:$HOME/.config/fcitx5/conf/pinyin.conf"
  "config/fcitx5/conf/quickphrase.conf:$HOME/.config/fcitx5/conf/quickphrase.conf"
  "config/fcitx5/conf/wayland.conf:$HOME/.config/fcitx5/conf/wayland.conf"
  "config/fcitx5/conf/xcb.conf:$HOME/.config/fcitx5/conf/xcb.conf"
  "config/foot/foot.ini:$HOME/.config/foot/foot.ini"
  "config/ghostty/config:$HOME/.config/ghostty/config"
  "config/git/common.conf:$HOME/.config/git/common.conf"
  "config/herdr/config.toml:$HOME/.config/herdr/config.toml"
  "config/hypr:$HOME/.config/hypr"
  "config/hyprland-mimeapps.list:$HOME/.config/hyprland-mimeapps.list"
  "config/kitty/kitty.conf:$HOME/.config/kitty/kitty.conf"
  "config/mimeapps.list:$HOME/.config/mimeapps.list"
  "config/mise/config.toml:$HOME/.config/mise/config.toml"
  "config/nvim/lazyvim.json:$HOME/.config/nvim/lazyvim.json"
  "config/OpenBangla/Keyboard.conf:$HOME/.config/OpenBangla/Keyboard.conf"
  "config/opencode/cli.json:$HOME/.config/opencode/cli.json"
  "config/opencode/opencode.json:$HOME/.config/opencode/opencode.json"
  "config/opencode/tui.jsonc:$HOME/.config/opencode/tui.jsonc"
  "config/qimgv/qimgv-gtk.conf:$HOME/.config/qimgv/qimgv-gtk.conf"
  "config/starship.toml:$HOME/.config/starship.toml"
  "config/superwhisper/preferences.json:$HOME/.config/superwhisper/preferences.json"
  "config/tmux/tmux.conf:$HOME/.config/tmux/tmux.conf"
  "config/user-dirs.dirs:$HOME/.config/user-dirs.dirs"
  "config/wireplumber/wireplumber.conf.d/ab13x-no-suspend.conf:$HOME/.config/wireplumber/wireplumber.conf.d/ab13x-no-suspend.conf"
  "config/wireplumber/wireplumber.conf.d/bluetooth-a2dp-autoconnect.conf:$HOME/.config/wireplumber/wireplumber.conf.d/bluetooth-a2dp-autoconnect.conf"
  "config/wireplumber/wireplumber.conf.d/kef-lsx-no-suspend.conf:$HOME/.config/wireplumber/wireplumber.conf.d/kef-lsx-no-suspend.conf"
  "config/xdg-desktop-portal/hyprland-portals.conf:$HOME/.config/xdg-desktop-portal/hyprland-portals.conf"
  "config/xdg-terminals.list:$HOME/.config/xdg-terminals.list"
  "config/omarchy/shell.json:$HOME/.config/omarchy/shell.json"
  "config/omarchy/branding/about.txt:$HOME/.config/omarchy/branding/about.txt"
  "config/omarchy/defaults/agent:$HOME/.config/omarchy/defaults/agent"
  "config/omarchy/defaults/dictation:$HOME/.config/omarchy/defaults/dictation"
  "config/omarchy/hooks/theme-set.d/10-owe-sync:$HOME/.config/omarchy/hooks/theme-set.d/10-owe-sync"
  "config/omarchy/themes/aether:$HOME/.config/omarchy/themes/aether"
  "config/omarchy/themes/the-flower:$HOME/.config/omarchy/themes/the-flower"
)

for entry in "${CONFIG_LINKS[@]}"; do
  IFS=":" read -r rel_src dest <<< "$entry"
  install_item "$DOTFILES_DIR/$rel_src" "$dest"
done

# Ensure hook script stays executable
if [[ -f "$DOTFILES_DIR/config/omarchy/hooks/theme-set.d/10-owe-sync" ]]; then
  chmod +x "$DOTFILES_DIR/config/omarchy/hooks/theme-set.d/10-owe-sync"
fi

# 3b. Local personal override files (never tracked in this public repo)
# Git: keep ~/.config/git/config as a real local file so `chgh` / `git config --global`
# never dirties the repo, and include shared defaults from common.conf.
if [[ -L "$HOME/.config/git/config" ]]; then
  backup_file "$HOME/.config/git/config" "$DOTFILES_DIR/config/git/common.conf"
  rm -f "$HOME/.config/git/config"
fi
if [[ ! -f "$HOME/.config/git/config" ]]; then
  cat > "$HOME/.config/git/config" <<'EOF'
[include]
	path = ~/.config/git/common.conf
EOF
  info "Created local ~/.config/git/config (set your name/email with 'git config --global' or 'chgh')"
elif ! git config --file "$HOME/.config/git/config" --get-all include.path 2>/dev/null | awk '$0 == "~/.config/git/common.conf" { found=1 } END { exit !found }'; then
  git config --file "$HOME/.config/git/config" --add include.path "~/.config/git/common.conf"
  ok "Added ~/.config/git/common.conf include to local ~/.config/git/config"
fi

# XCompose: create untracked ~/.XCompose.local stub if missing
if [[ ! -e "$HOME/.XCompose.local" ]]; then
  cat > "$HOME/.XCompose.local" <<'EOF'
# Personal Compose key identification sequences (local, untracked)
# <Multi_key> <space> <n> : "Your Name"
# <Multi_key> <space> <e> : "you@example.com"
EOF
  info "Created local ~/.XCompose.local stub"
fi

# chgh: keep profiles.json local with mode 0600 (never symlinked into the public repo)
chmod 700 "$HOME/.config/chgh"
if [[ ! -e "$HOME/.config/chgh/profiles.json" && -f "$DOTFILES_DIR/config/chgh/profiles.example.json" ]]; then
  install -m 600 "$DOTFILES_DIR/config/chgh/profiles.example.json" "$HOME/.config/chgh/profiles.json"
  info "Seeded local ~/.config/chgh/profiles.json (0600) from example — run 'chgh' to add accounts"
fi

# 4. Omarchy plugins (in-repo)
OMARCHY_PLUGINS=(
  "io.github.shrobin13.global-window-tree"
  "sheikh-robin.notification-center"
  "sheikh-robin.system-stats"
)

for plugin in "${OMARCHY_PLUGINS[@]}"; do
  src="$DOTFILES_DIR/config/omarchy/plugins/$plugin"
  dest="$HOME/.config/omarchy/plugins/$plugin"
  install_item "$src" "$dest"
  if [[ -f "$src/manage.py" ]]; then
    chmod +x "$src/manage.py" "$dest/manage.py"
  fi
done

# 4b. External Omarchy plugins (cloned automatically if absent)
sticky_dest="$HOME/.config/omarchy/plugins/io.github.charismapribadi.sticky-notes"
sticky_repo="https://github.com/shrobin13/omarchy-pribadi-notes"
if [[ -e "$sticky_dest" ]]; then
  ok "Plugin already present: $sticky_dest"
elif (( SKIP_CLONES )); then
  info "Skipping clone of sticky-notes (--skip-clones)."
elif command -v git >/dev/null 2>&1; then
  info "Cloning sticky-notes plugin from $sticky_repo..."
  if git clone "$sticky_repo" "$sticky_dest"; then
    ok "Cloned: $sticky_dest"
  else
    warn "Failed to clone $sticky_repo (network offline?)"
  fi
fi
if [[ -x "$sticky_dest/bin/omarchy-sticky-notes" ]]; then
  ln -sfn "$sticky_dest/bin/omarchy-sticky-notes" "$HOME/.local/bin/omarchy-sticky-notes"
  ok "Linked: $HOME/.local/bin/omarchy-sticky-notes -> $sticky_dest/bin/omarchy-sticky-notes"
fi

# 4c. External git-hosted Omarchy themes
OMARCHY_GIT_THEMES=(
  "abyssal-cartographer|https://github.com/leaflessbranch/omarchy-abyssal-cartographer-theme.git"
  "blackgold|https://github.com/HANCORE-linux/omarchy-blackgold-theme"
  "mechanoonna|https://github.com/HANCORE-linux/omarchy-mechanoonna-theme"
  "whitegold|https://github.com/HANCORE-linux/omarchy-whitegold-theme"
  "yuletide|https://github.com/OldJobobo/omarchy-yuletide-theme"
)

if (( SKIP_CLONES )); then
  info "Skipping git theme clones (--skip-clones)."
elif command -v git >/dev/null 2>&1; then
  for entry in "${OMARCHY_GIT_THEMES[@]}"; do
    IFS="|" read -r theme_name theme_url <<< "$entry"
    theme_dest="$HOME/.config/omarchy/themes/$theme_name"
    if [[ -d "$theme_dest" ]]; then
      ok "Theme already present: $theme_name"
    else
      info "Cloning theme $theme_name..."
      if git clone --depth=1 "$theme_url" "$theme_dest"; then
        ok "Cloned theme: $theme_name"
      else
        warn "Failed to clone theme $theme_name from $theme_url"
      fi
    fi
  done
fi

# 5. User binaries
BIN_SCRIPTS=(
  "download"
  "hypr-zoom"
  "hypr-zoom-load"
  "hypr-zoom-rebuild"
  "hypr-zoom-uninstall"
)

for script in "${BIN_SCRIPTS[@]}"; do
  src="$DOTFILES_DIR/bin/$script"
  dest="$HOME/.local/bin/$script"
  install_item "$src" "$dest"
  chmod +x "$src" "$dest"
done

# 6. Tools & native plugins
install_item "$DOTFILES_DIR/tools/hypr-zoom-pan" "$HOME/.local/src/hypr-zoom-pan"

if [[ -d "$HOME/.local/src/hypr-zoom-pan" ]]; then
  missing_hypr_deps=()
  command -v cmake >/dev/null 2>&1 || missing_hypr_deps+=("cmake")
  command -v pkg-config >/dev/null 2>&1 || missing_hypr_deps+=("pkg-config (pkgconf)")
  if ! command -v g++ >/dev/null 2>&1 && ! command -v clang++ >/dev/null 2>&1 && ! command -v c++ >/dev/null 2>&1; then
    missing_hypr_deps+=("C++ compiler (gcc)")
  fi
  if command -v pkg-config >/dev/null 2>&1 && ! pkg-config --exists hyprland 2>/dev/null; then
    missing_hypr_deps+=("hyprland dev headers ($(pkg-config --print-errors --exists hyprland 2>&1 | tr '\n' ' '))")
  fi

  if (( ${#missing_hypr_deps[@]} == 0 )); then
    src_dir="$HOME/.local/src/hypr-zoom-pan"
    build_dir="$src_dir/build"
    # Clear stale CMake cache if the source directory moved (e.g. repo restructured).
    if [[ -f "$build_dir/CMakeCache.txt" ]]; then
      cached_src="$(sed -n 's/^CMAKE_HOME_DIRECTORY:INTERNAL=//p' "$build_dir/CMakeCache.txt" | head -n 1)"
      actual_src="$(readlink -f "$src_dir" 2>/dev/null || printf '%s' "$src_dir")"
      resolved_cached="$(readlink -f "$cached_src" 2>/dev/null || printf '%s' "$cached_src")"
      if [[ -n "$cached_src" && "$resolved_cached" != "$actual_src" && "$cached_src" != "$src_dir" ]]; then
        info "Removing stale CMake build cache ($cached_src -> $src_dir)..."
        rm -rf "$build_dir"
      fi
    fi

    info "Building hypr-zoom-pan plugin..."
    build_log="$(mktemp)"
    if cmake -S "$src_dir" -B "$build_dir" >"$build_log" 2>&1 && \
       cmake --build "$build_dir" -j"$(nproc)" >>"$build_log" 2>&1 && \
       cmake --install "$build_dir" >>"$build_log" 2>&1; then
      ok "Built and installed hypr-zoom-pan.so -> $HOME/.local/lib/hypr-zoom-pan/"
    else
      warn "hypr-zoom-pan build failed (run hypr-zoom-rebuild after fixing):"
      tail -n 20 "$build_log" >&2
    fi
    rm -f "$build_log"
  else
    warn "Skipping hypr-zoom-pan build — missing: ${missing_hypr_deps[*]}"
  fi
fi

if [[ -d "$DOTFILES_DIR/tools/chgh" ]]; then
  missing_chgh_deps=()
  command -v make >/dev/null 2>&1 || missing_chgh_deps+=("make")
  command -v go >/dev/null 2>&1 || missing_chgh_deps+=("go")

  if (( ${#missing_chgh_deps[@]} == 0 )); then
    info "Building and installing chgh..."
    chgh_log="$(mktemp)"
    if make -C "$DOTFILES_DIR/tools/chgh" install >"$chgh_log" 2>&1; then
      ok "Built and installed chgh -> $HOME/.local/bin/chgh"
    else
      warn "chgh build failed (run 'make -C $DOTFILES_DIR/tools/chgh install' after fixing):"
      tail -n 20 "$chgh_log" >&2
    fi
    rm -f "$chgh_log"
  elif [[ -x "$DOTFILES_DIR/tools/chgh/chgh" ]]; then
    install -m 755 "$DOTFILES_DIR/tools/chgh/chgh" "$HOME/.local/bin/chgh"
    ok "Installed prebuilt chgh -> $HOME/.local/bin/chgh"
  else
    warn "Skipping chgh build — missing: ${missing_chgh_deps[*]}"
  fi
fi

# 7. Fcitx5 + OpenBangla Keyboard activation
if [[ ! -f /usr/share/omarchy/default/environment.d/10-omarchy-fcitx.conf ]]; then
  cat > "$HOME/.config/environment.d/10-fcitx.conf" <<'EOF'
INPUT_METHOD=fcitx
QT_IM_MODULE=fcitx
XMODIFIERS=@im=fcitx
SDL_IM_MODULE=fcitx
EOF
  info "Wrote ~/.config/environment.d/10-fcitx.conf (non-Omarchy environment)"
fi

if command -v systemctl >/dev/null 2>&1 && systemctl --user list-unit-files omarchy-fcitx5.service >/dev/null 2>&1; then
  if systemctl --user enable omarchy-fcitx5.service >/dev/null 2>&1; then
    ok "Enabled omarchy-fcitx5.service"
  fi
  if [[ -n "${WAYLAND_DISPLAY:-}" ]] && command -v fcitx5 >/dev/null 2>&1; then
    if systemctl --user is-active --quiet omarchy-fcitx5.service >/dev/null 2>&1; then
      if command -v busctl >/dev/null 2>&1; then
        busctl --user call org.fcitx.Fcitx5 /controller org.fcitx.Fcitx.Controller1 ReloadConfig >/dev/null 2>&1 || true
      fi
      ok "Reloaded running fcitx5 configuration"
    else
      if systemctl --user start omarchy-fcitx5.service >/dev/null 2>&1; then
        ok "Started omarchy-fcitx5.service"
      else
        warn "Could not start omarchy-fcitx5.service right now (it will start on next graphical login)"
      fi
    fi
  fi
fi

if [[ -f /usr/lib/fcitx5/openbangla.so ]]; then
  ok "OpenBangla Fcitx5 addon verified (/usr/lib/fcitx5/openbangla.so — Avro Phonetic configured)"
else
  warn "OpenBangla Fcitx5 addon not found yet; install 'openbangla-keyboard-fcitx-git' then restart fcitx5"
fi

# 8. Rescan Omarchy shell plugins (layout & enabled plugins come from symlinked shell.json)
if command -v omarchy-shell >/dev/null 2>&1; then
  info "Rescanning Omarchy shell plugins..."
  omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
fi

bold "\n✅ Setup complete!"
if command -v mise >/dev/null 2>&1; then
  echo -e "   Sync mise toolchains with: ${CYAN}mise install${NC}"
fi
if [[ -f "$DOTFILES_DIR/packages/aur.txt" ]]; then
  echo -e "   Optional extra AUR apps:   ${CYAN}./install.sh --install-all-aur${NC}"
fi
if command -v zsh >/dev/null 2>&1; then
  if [[ "${SHELL:-}" != */zsh ]]; then
    echo -e "   Start zsh with ${CYAN}zsh${NC} (or set default: ${CYAN}chsh -s \"$(command -v zsh)\"${NC})"
  else
    echo -e "   Reload your shell with: ${CYAN}source ~/.zshrc${NC} or restart your terminal."
  fi
fi
echo ""
