# UKE Hyprland offline overlay

This folder adds a **TTY + GDM + Hyprland** image variant to the build without
changing any existing image recipe. The image boots to GDM; entering the
password for `UKE` starts the single Hyprland session with the exact captured
configuration, wallpaper and performance tuning.

## Files

- `uke-ii-ags-offline.tar.zst.part00 … part15` — the highly compressed, fully
  offline bundle split into 90 MB parts so every file stays under GitHub's
  100 MB limit. The workflow reassembles them and verifies SHA256
  `ad1c7e2fb508b826837e2867318e3311f2bb0296acfc15224b2bf5bf7796bcd9`.
  Contents: 1,325 RPMs with exact versions, AGS v1.8.2 payload, Python venv,
  fonts, OneUI/Bibata themes, exact dotfiles, wallpaper, CPU/GPU tuning
  helpers. KDE desktop session packages are excluded; Konsole and its KDE
  framework dependencies are kept.
- `provision.sh` — runs inside the TTY rootfs: creates `UKE` / `FEDORA` with
  `wheel` and passwordless sudo, configures GDM with one Hyprland session,
  and runs the bundle's `install.sh` offline.
- `apply-overlay.sh` — host-side: extracts the bundle into the built rootfs,
  runs `provision.sh`, rebuilds `userdata.img`, and assembles the pair.
- `assemble-pair-from-tty.sh` — vendored copy of the builder script, extended
  to accept the `hyprland` profile.

## Build

Trigger **Build UKE Hyprland (TTY + GDM) Image** manually. It is the only
workflow with a build job; the baseline build workflow is manual-only too, so
no `push` trigger lingers.

## Login

- User: `UKE`
- Password: `FEDORA`
- Session: Hyprland (only desktop session installed)
- Autologin: disabled, as requested
