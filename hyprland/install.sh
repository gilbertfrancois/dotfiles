#!/usr/bin/env bash
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_ROOT="$(dirname "$DOTFILES")"

# ─────────────────────────────────────────────────────────────────
# link <src> <dst>
#   - already correct symlink  → skip
#   - symlink pointing elsewhere → re-link
#   - real file/dir             → back up to <dst>.bak, then link
# ─────────────────────────────────────────────────────────────────
link() {
    local src="$1" dst="$2"
    if [[ -L "$dst" ]]; then
        [[ "$(readlink "$dst")" == "$src" ]] && {
            echo "  skip (up to date): $dst"
            return
        }
        rm "$dst"
    elif [[ -e "$dst" ]]; then
        echo "  backup: $dst → $dst.bak"
        mv "$dst" "$dst.bak"
    fi
    mkdir -p "$(dirname "$dst")"
    ln -sf "$src" "$dst"
    echo "  linked: $dst"
}

install_dnf() {
    sudo dnf -y copr enable lionheartp/Hyprland
    sudo dnf install -y hyprland hyprland-guiutils hypridle
    sudo dnf install -y xdg-desktop-portal-hyprland xdg-desktop-portal-gtk \
        xorg-x11-fonts-misc xorg-x11-fonts-75dpi xorg-x11-fonts-100dpi xorg-x11-fonts-Type1

}

# ─────────────────────────────────────────────────────────────────
echo ""
echo "==> Install packages"
if [ -z "${DOTFILES_ANSIBLE:-}" ]; then
    install_dnf
fi

echo ""
echo "==> Hyprland ecosystem"
link "$DOTFILES/hypr" "$HOME/.config/hypr"
mkdir -p "$HOME/.config/uwsm"
link "$DOTFILES/uwsm/env-hyprland" "$HOME/.config/uwsm/env-hyprland"
link "$DOTFILES/btop" "$HOME/.config/btop"
link "$DOTFILES_ROOT/zathura" "$HOME/.config/zathura"
link "$DOTFILES_ROOT/yazi" "$HOME/.config/yazi"
link "$DOTFILES/xdg-desktop-portal" "$HOME/.config/xdg-desktop-portal"
mkdir -p "$HOME/.local/share/applications"
# cp "$DOTFILES/applications/*" "$HOME/.local/share/applications/"

echo ""
echo "==> libinput quirks (docked USB keyboards are external, see file)"
sudo install -Dm644 "$DOTFILES/libinput/local-overrides.quirks" /etc/libinput/local-overrides.quirks
echo "  installed: /etc/libinput/local-overrides.quirks"

echo "==> udev: dock keyboard wake (hub/bridge wakeup, s2idle on AC)"
sudo install -Dm644 "$DOTFILES/udev/60-dock-wakeup.rules" /etc/udev/rules.d/60-dock-wakeup.rules
sudo udevadm control --reload
sudo udevadm trigger --subsystem-match=usb --subsystem-match=pci --subsystem-match=power_supply --action=add
echo "  installed: /etc/udev/rules.d/60-dock-wakeup.rules"

echo ""
echo "==> Noctalia shell"
"$DOTFILES_ROOT/noctalia/install.sh"

echo ""
echo "==> Terminals"
link "$DOTFILES_ROOT/kitty/kitty_linux" "$HOME/.config/kitty"
link "$DOTFILES_ROOT/foot" "$HOME/.config/foot"

echo ""
echo "==> foot-launch wrapper"
mkdir -p "$HOME/.local/bin"
cp -f "$DOTFILES_ROOT/foot/foot-launch.sh" "$HOME/.local/bin/foot-launch"
chmod +x "$HOME/.local/bin/foot-launch"
echo "  installed: ~/.local/bin/foot-launch"

echo ""
echo "==> Desktop entries"
mkdir -p "$HOME/.local/share/applications"
cp -f "$DOTFILES_ROOT/foot/foot.desktop" "$HOME/.local/share/applications/foot.desktop"
update-desktop-database "$HOME/.local/share/applications/" 2>/dev/null || true
echo "  installed: ~/.local/share/applications/foot.desktop"

echo ""
echo "==> Systemd user services"
mkdir -p "$HOME/.config/systemd/user"
cp -f "$DOTFILES_ROOT/foot/foot-color-monitor.service" \
    "$HOME/.config/systemd/user/foot-color-monitor.service"
systemctl --user daemon-reload
systemctl --user enable --now foot-color-monitor.service
echo "  foot-color-monitor.service: enabled and running"

# hypridle only makes sense under Hyprland, but the packaged unit's
# WAYLAND_DISPLAY condition also matches GNOME's Wayland session -- gate
# it on the compositor so it doesn't start (and error) under GNOME.
mkdir -p "$HOME/.config/systemd/user/hypridle.service.d"
link "$DOTFILES/systemd/hypridle.service.d/override.conf" \
    "$HOME/.config/systemd/user/hypridle.service.d/override.conf"
systemctl --user daemon-reload
systemctl --user enable hypridle.service
echo "  hypridle.service: gated to Hyprland sessions only"

echo ""
echo "==> Default printer (office Lexmark / home HP, picked by network)"
link "$DOTFILES_ROOT/bin/printer-default" "$HOME/.local/bin/printer-default"
link "$DOTFILES/systemd/printer-default.service" "$HOME/.config/systemd/user/printer-default.service"
link "$DOTFILES/systemd/printer-default.timer" "$HOME/.config/systemd/user/printer-default.timer"
systemctl --user daemon-reload
systemctl --user enable --now printer-default.timer
echo "  printer-default.timer: enabled and running"
"$HOME/.local/bin/printer-default" || true
echo "  duplex default for both printers is written by printer-default"

echo ""
echo "Done. Log out and back in (or restart Hyprland) for all changes to take effect."
