#!/bin/bash
set -e

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$REPO_DIR/scripts/dwm-utils.sh"

RED='\033[0;31m' GREEN='\033[0;32m' YELLOW='\033[1;33m' CYAN='\033[0;36m' NC='\033[0m'
info() { printf "${CYAN}[INFO]${NC} %s\n" "$1"; }
ok()   { printf "${GREEN}[OK]${NC} %s\n" "$1"; }
warn() { printf "${YELLOW}[WARN]${NC} %s\n" "$1"; }
err()  { printf "${RED}[ERROR]${NC} %s\n" "$1"; }
source "$REPO_DIR/scripts/post-install.sh"

# Packages for the optional GTK look (used by setup_gtk_look in scripts/post-install.sh): the
# Papirus icons, plus what building Materia from its GitHub repo needs (Meson, Ninja, npm for
# Sass, and the GTK2 engine + base themes it relies on) and fontforge, which builds the Inter
# Nerd Font Propo GTK font from source. Materia and Bibata themselves are not
# packages: they are fetched from GitHub.
install_gtk_theme_packages() { install_packages papirus-icon-theme meson ninja npm gnome-themes-extra gtk-engine-murrine fontforge; }

command -v pacman &>/dev/null || { err "This installer requires Arch Linux (pacman not found)."; exit 1; }

BG_DIR="$HOME/Pictures/backgrounds"

echo ""
echo "╔═══════════════════════════════════════════╗"
echo "║        dwm-tudor Installer (Arch)         ║"
echo "╚═══════════════════════════════════════════╝"
echo ""
info "Package manager: $PKG_CMD"

# ── Build dependencies ───────────────────────────────────
info "Installing build dependencies..."
install_packages base-devel libx11 libxft libxinerama imlib2 libxcb xcb-util freetype2 fontconfig pam cairo gdk-pixbuf2

if pacman -Qq 2>/dev/null | grep -q '^xlibre'; then
    info "Xlibre detected — skipping xorg-server."
elif ! pacman -Qi xorg-server &>/dev/null; then
    install_packages xorg-server
fi
install_packages xorg-xinit xorg-xrandr xorg-xsetroot xorg-xset
ok "Build dependencies installed."

# ── Runtime dependencies ─────────────────────────────────
info "Installing runtime dependencies..."
install_packages rofi picom dunst feh papirus-icon-theme flameshot copyq pamixer dex mate-polkit alsa-utils git unzip xclip \
    xorg-xprop xdotool xorg-setxkbmap thunar gvfs tumbler thunar-archive-plugin nwg-look xdg-user-dirs xdg-utils \
    xdg-desktop-portal-gtk pipewire pavucontrol gnome-keyring networkmanager network-manager-applet \
    libnotify rsync xprintidle
install_packages python-gobject gtk3 || warn "Control Center needs GTK 3 and python-gobject."
    install_packages xorg-xinput bluez bluez-utils blueman pavucontrol || warn "Some Control Center packages are missing."
ok "Runtime dependencies installed."

# ── Qt / GTK theming ─────────────────────────────────────
info "Installing Qt/GTK dark-mode dependencies..."
# dconf: required for gsettings to persist GTK color-scheme changes
# qt6ct / qt5ct: QT_QPA_PLATFORMTHEME backend for Qt dark mode in standalone WMs
install_packages dconf
install_packages qt6ct 2>/dev/null || install_packages qt5ct 2>/dev/null \
    || warn "Neither qt6ct nor qt5ct found in repos — Qt apps may not respect dark mode."
ok "Qt/GTK theming dependencies installed."

# ── Fonts ────────────────────────────────────────────────
info "Installing fonts..."
install_packages noto-fonts-emoji ttf-jetbrains-mono-nerd ttf-meslo-nerd ttf-iosevka-nerd
FONT_DIR="$HOME/.local/share/fonts"
mkdir -p "$FONT_DIR"
if [ -d "$REPO_DIR/config/polybar/fonts" ]; then
    cp -r "$REPO_DIR/config/polybar/fonts/"* "$FONT_DIR/"
fi
fc-cache -f >/dev/null 2>&1
if fc-list 2>/dev/null | grep -qi "JetBrainsMono Nerd Font"; then
    ok "JetBrainsMono Nerd Font available."
else
    warn "JetBrainsMono Nerd Font NOT found by fontconfig - icons in the bar/terminal/rofi will show as boxes."
fi
if fc-list 2>/dev/null | grep -qi "MesloLGS Nerd Font Mono"; then
    ok "MesloLGS Nerd Font Mono available."
else
    warn "MesloLGS Nerd Font Mono NOT found by fontconfig."
fi
if fc-list 2>/dev/null | grep -qi "Iosevka Nerd Font"; then
    ok "Iosevka Nerd Font available."
else
    warn "Iosevka Nerd Font NOT found by fontconfig."
fi
ok "Fonts installed."

# ── Terminal emulator ────────────────────────────────────
terminal=""
for t in ghostty kitty alacritty; do command -v "$t" &>/dev/null && { terminal="$t"; break; }; done

if [ -n "$terminal" ]; then
    ok "Terminal already installed: $terminal"
else
    info "No supported terminal found — installing alacritty..."
    install_packages alacritty 2>/dev/null || warn "alacritty not in repos — install manually"
fi

# ── Polybar + XDG dirs + wallpapers ──────────────────────
install_packages polybar
command -v xdg-user-dirs-update &>/dev/null && xdg-user-dirs-update

mkdir -p "$HOME/Pictures"
if [ ! -d "$BG_DIR" ]; then
    info "Downloading wallpapers..."
    git clone https://github.com/tudorioan1/backgrounds.git "$BG_DIR" 2>/dev/null \
        && ok "Wallpapers downloaded to $BG_DIR" \
        || warn "Failed to download wallpapers. Add your own to $BG_DIR."
else
    ok "Wallpapers already present."
fi



# ── Display manager ──────────────────────────────────────
currentdm=""
for dm in sddm lightdm gdm; do command -v "$dm" &>/dev/null && { currentdm="$dm"; break; }; done

if [ -n "$currentdm" ]; then
    ok "Display manager already installed: $currentdm"
else
    info "No display manager found — installing SDDM..."
    install_packages sddm
    sudo systemctl enable sddm
    ok "SDDM installed and enabled."
fi

# ── Back up the files this install is about to change ─────
backup_user_files

# ── Build & Install ──────────────────────────────────────
cd "$REPO_DIR"
# Build as the normal user (root-owned objects break later rebuilds), install as root.
make clean
make
sudo make install

# ── Optional setup (asked at the end) ────────────────────
# Each step asks first and is skipped without a terminal; see scripts/post-install.sh
setup_gtk_look
setup_bash_prompt
setup_default_browser

# ── Done ─────────────────────────────────────────────────
echo ""
echo "╔═══════════════════════════════════════════╗"
echo "║          Installation Complete!           ║"
echo "╚═══════════════════════════════════════════╝"
echo ""
info "Detected: $DISTRO_NAME"
if [ -n "${BACKUP_DIR:-}" ]; then
    info "Your previous files were backed up to: $BACKUP_DIR"
fi
echo "  • Edit config.h to customize, then: make && sudo make install"
echo "  • Log out and select 'dwm', or start with: startx"
echo ""
echo "  SUPER+/   keybind viewer     SUPER+X  terminal (alacritty by default)"
echo "  SUPER+F1  dwm control center SUPER+R  app launcher (rofi)"
echo "  SUPER+Q   close window"
echo ""
echo "  Full reference: SUPER+/ in dwm"
echo ""
