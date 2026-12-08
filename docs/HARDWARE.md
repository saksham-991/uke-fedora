# Hardware bring-up status (developer view)

Status of each block on Xiaomi Pad 7 (`uke`, SM7675) for people working on the
port. This is not the user-facing table in `README.md`: it records evidence and
the technical blocker, not the marketing status.

Legend: **verified** — checked on the tablet; **reported** — owner report, no
measurement; **partial** — works with a known limitation; **broken** — does not
work; **untested** — never tried on hardware; **blocked** — needs a driver or
firmware bring-up before it can be tested.

| Block | Status | Evidence | Blocker / next step |
| --- | --- | --- | --- |
| KDE Plasma desktop | verified | r1, owner report | — |
| GNOME desktop | verified | r1, owner report | — |
| Sway / Hyprland / i3wm / xfce / lxqt / cinnamon | verified | owner report | — |
| TTY / Phosh / Plasma Mobile | untested | — | built, never booted on the tablet |
| Display, TM panel | verified | native DPU/DSI, r1 | white screen for ~2-3 s during handoff |
| Display, CSOT panel | untested | runtime variant selection exists | needs a CSOT tablet |
| Refresh rates | verified | 60-144 Hz observed, manual switching reliable | VRR disabled |
| Touch (NT36532) | verified | TM tablet | 10-point multitouch working |
| GPU OpenGL | verified | `freedreno` renderer, glmark2 ≈ 5-6K | — |
| GPU Vulkan | verified | `freedreno` renderer, vkmark ≈ 8K | — |
| Video decode (H.264/HEVC) | verified | `/dev/video*` present, HW decode works | — |
| CPU / DVFS | verified | all cores | — |
| Storage (UFS, growfs) | verified | rootfs grows to partition | — |
| Wi-Fi | verified | connects, transfers | — |
| Bluetooth | verified | KB, mouse, headphones tested | factory MAC missing; `btmgmt public-addr` workaround |
| Audio playback | verified | all speakers, root + user sessions | — |
| Microphones | verified | recording works | — |
| Cameras | partial | WIP | no capture path verified yet |
| Stylus | broken | — | no pen input |
| Magnetic keyboard (Focus WN8030 / pogo) | verified | KB/touchpad, Caps Lock, backlight (Ctrl+Alt+3/4) | MiAuth disabled (`mi_auth=0`) |
| Sensors (IMU, compass, proximity, cover) | partial | cover detection works | per-sensor verification missing |
| USB-C OTG | verified | mouse, KB, hub via adapter | — |
| USB CDC ACM | partial | manual on/off works | off by default |
| External display (DP/HDMI) | untested | — | DP stack in `fix/usb-c-display-alt-mode` |
| Charging | partial | percentage and status | 20-25W observed vs 45W spec; fast charge, limits, bypass unverified |
| Battery percentage | reported | KDE applet | — |
| Battery time estimate | partial | works intermittently | driver patch `0127-qcom-battmgr-report-energy-in-mah` on branch `fix/battmgr-energy-mah`; needs consistent device test |
| Suspend / wake | verified | basic suspend works | — |
| Reboot | verified | works | — |
| Shutdown | partial | can hang or reboot | — |
| zram swap | verified | `zram-generator`, `CONFIG_ZRAM=m` | — |
| Hexagon v73 NPU (CDSP) | untested | kernel CDSP PAS, FastRPC and PD mapper support added; CDSP firmware, shell and skels packaged in the image | boot the image, check `/dev/fastrpc-cdsp`, `uke-npu status` and the DSP shell; a Linux FastRPC client for the HTP runtime is still needed |
| Boot reliability | verified | issue #8 closed | reporter tablet fault, not the port |

## Notes for bring-up work

- **Video** needs a new `videocc-cliffs` clock/power driver, Iris platform data
  for `qcom,cliffs-iris`, media config and the vendor-signed VPU firmware. The
  OEM DTB describes the block at `0x0aa00000` with the same layout as SM8550.
- **Firmware for video is not in the fastboot package.** Only names such as
  `vpu30_2v.mbn` appear in `super.img`; the files live on the `firmware`
  partition, which this package does not flash. Dump it from the tablet (TWRP or
  a rooted Android) or from a full OTA that includes the firmware partition.
- **Bluetooth** address: the factory MAC is not exposed; `btmgmt public-addr`
  works around it, but a proper fix belongs in the driver or ABL handoff.
- **Battery energy**: the charger reports capacity in mAh while the driver only
  exported `ENERGY_*` for mWh. Patch derived energy from charge × voltage.
- **Boot loop**: userspace does not write `boot_a`; the fastboot fallback is an
  ABL-side decision (slot or boot-attempt state) or repeated boot failures.
- **External display**: DP alt mode stack in `fix/usb-c-display-alt-mode` branch; needs device validation.

- **Hexagon v73 NPU (CDSP)**: the CDSP at `0x32300000` boots through PAS
  (`qcom,cliffs-cdsp-pas`, firmware `cdsp.mdt`/`cdsp_dtb.mdt`), the OEM
  `adsprpc` graph is translated to `qcom,fastrpc` with label `cdsp`, and the PD
  mapper answers `msm/cdsp/root_pd` (instance 76, as in the tablet's
  `cdspr.jsn`). The image carries the CDSP firmware, `fastrpc_shell_unsigned_3`
  and the v73 HTP skels under `/usr/share/uke-npu`, with a udev rule and
  `uke-npu-shell.service`. `uke-npu status` reports the kernel side. The Android
  HTP runtime uses the bionic `libcdsprpc.so`, which does not run on Fedora; a
  glibc FastRPC client (for example hexagonrpc-based) is the remaining
  userspace piece. Details and verification commands: [NPU.md](NPU.md).

## Verification commands

```sh
# display and GPU
cat /sys/class/drm/card0/device/uevent
glxinfo -B 2>/dev/null | head

# video (after bring-up)
dmesg | grep -i iris
ls -l /dev/video*
v4l2-ctl --list-formats

# battery
upower --dump | grep -E 'energy|percentage'

# bluetooth
bluetoothctl list
journalctl -b -u uke-bluetooth-address

# zram
zramctl
swapon --show
```