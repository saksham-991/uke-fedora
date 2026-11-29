#!/bin/bash
# Runs INSIDE the TTY rootfs chroot. Creates the UKE account, wires GDM to a
# single Hyprland session, and installs the offline bundle.
set -Eeuo pipefail

# --- account: UKE / FEDORA, full wheel + passwordless sudo ---
if ! id UKE >/dev/null 2>&1; then
    /usr/sbin/useradd --create-home --groups wheel UKE
fi
printf 'UKE:FEDORA\n' | /usr/sbin/chpasswd
/usr/bin/chage -M -1 -m 0 -I -1 -E -1 UKE 2>/dev/null || true
printf 'UKE ALL=(ALL:ALL) NOPASSWD:ALL\n' > /etc/sudoers.d/00-uke
chmod 440 /etc/sudoers.d/00-uke

# The overlay rebuilds the ext4 userdata image outside the builder's SELinux
# labeling container, so boot permissive to avoid label-mismatch denials.
if [ -f /etc/selinux/config ]; then
    sed -i 's/^SELINUX=enforcing/SELINUX=permissive/' /etc/selinux/config
fi

# --- GDM: password login, one desktop (Hyprland) ---
mkdir -p /etc/gdm /usr/share/wayland-sessions /var/lib/AccountsService/users
cat > /etc/gdm/custom.conf <<'EOF'
[daemon]
AutomaticLoginEnable=false
TimedLoginEnable=false
WaylandEnable=true
InitialSetupEnable=false

[security]

[xdmcp]

[chooser]

[debug]
EOF
cat > /usr/share/wayland-sessions/hyprland.desktop <<'EOF'
[Desktop Entry]
Name=Hyprland
Comment=Hyprland Wayland compositor
Exec=/usr/bin/Hyprland
Type=Application
DesktopNames=Hyprland
EOF
cat > /var/lib/AccountsService/users/UKE <<'EOF'
[User]
Language=
Session=hyprland
XSession=hyprland
SystemAccount=false
EOF
chmod 600 /var/lib/AccountsService/users/UKE

/usr/bin/systemctl enable gdm.service 2>/dev/null || true
/usr/bin/systemctl set-default graphical.target

# --- install the exact dotfiles/RPM set offline ---
cd /opt/hyprland-bundle
SUDO_USER=UKE bash install.sh

# Chroot has no user runtime dir, so pre-enable the child-affinity user unit.
mkdir -p /home/UKE/.config/systemd/user/default.target.wants
ln -sfn ../ags-child-affinity.service \
    /home/UKE/.config/systemd/user/default.target.wants/ags-child-affinity.service
chown -R UKE:UKE /home/UKE

printf 'Hyprland provisioning complete\n'
