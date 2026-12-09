# Hexagon v73 NPU (CDSP) on Uke

This records what the port does for the NPU on Xiaomi Pad 7 / POCO Pad X1
(`uke`, SM7675, Hexagon v73) and what is still missing. The NPU work runs on the
CDSP (compute DSP), not on the ADSP used by audio and sensors.

## Kernel path

| Piece | Where | What it does |
| --- | --- | --- |
| CDSP PAS | `senemos-uke-kernel/patches/boot/0063-cliffs-cdsp-pas.patch` | matches `qcom,cliffs-cdsp-pas`: PAS 18, DTB PAS 0x25, minidump 7, sysmon `cdsp`, SSCTL 0x17, SMEM host 5, crash reason 601, CX/MX/NSP proxy rails, auto boot |
| CDSP FastRPC | `senemos-uke-kernel/src/boot/uke-abl.c` (`uke_cdsp_fastrpc`) | translates the OEM `qcom,msm-fastrpc-rpmsg` node under the CDSP glink edge to `qcom,fastrpc`, label `cdsp`, non-secure domain, with compute banks cb1-8 and cb15-17 copied from the OEM adsprpc graph; the secure bank cb9 and the OEM context nodes stay disabled |
| PD mapper | `senemos-uke-kernel/patches/7.3.0/0028-uke-protection-domain-map.patch` | answers servreg for `msm/cdsp/root_pd` instance 76, matching the tablet's `cdspr.jsn` |
| Config | `senemos-uke-kernel/configs/uke.config` | FastRPC, PD mapper, PAS, glink, QRTR, QMP as modules |
| Module loading | `configs/uke.config`, `packaging/native/native.config` | `MODULE_SIG_FORCE` unset and no forced integrity lockdown (the lockdown LSM still selects `MODULE_SIG`), so a vermagic-matching module loads with `insmod`/`modprobe` |
| Firmware and DSP files | `npu/` in this repository | `cdsp.mdt`, `cdsp.b*`, `cdsp_dtb.*`, `fastrpc_shell_unsigned_3`, v73 HTP skels |
| Bring-up policy | `npu/udev`, `npu/systemd`, `npu/modules-load.d` | module load, `/dev/fastrpc-cdsp` access, unsigned-PD shell |

The CDSP is not started from the early initramfs (the boot payload explicitly
excludes `qcom_q6v5_pas`); it starts after the root filesystem is mounted and
the signed OEM firmware is available.

## Verification on the tablet (Android, before flashing)

The OEM ABL FDT was dumped from `/sys/firmware/fdt` and the CDSP graph checked
against it:

- `/soc/remoteproc-cdsp@32300000` is `qcom,cliffs-cdsp-pas` with CX/MX/NSP
  supplies, `xo`, wdog/fatal/handover/ready/stop-ack interrupts, a stop SMEM
  state and `memory-region = <cdsp_region, q6_cdsp_dtb_region>`.
- The CDSP FastRPC node has `qcom,glink-channels = "fastrpcglink-apps-dsp"` and
  compute banks labelled `cdsprpc-smd` on the apps SMMU (0xc01-0xc08,
  0xc0c-0xc0e); cb9 is the secure bank.
- `/vendor/firmware_mnt/image/cdspr.jsn` names `msm/cdsp/root_pd` with instance
  76.

`tests/abl-dt-check.cpp` plus `uke-abl.c` compiled against libfdt on the real
dumped FDT returns `Uke DT admitted` and the transformed tree contains the
`cdsp` FastRPC node with its compute banks.

## On the Fedora image

```sh
uke-npu status
uke-npu start
journalctl -u uke-npu-shell.service
dmesg | grep -iE 'cdsp|fastrpc|q6v5'
ls -l /dev/fastrpc-cdsp*
ldconfig -p | grep cdsprpc
ls /usr/lib/dsp/cdsp
```

A working bring-up shows the `cdsp` remoteproc as `running`, `/dev/fastrpc-cdsp`
present and either the open `libcdsprpc.so` (from `qualcomm/fastrpc`) or the
`uke-npu-shell.service` owning the protection domain. A build is not a boot
test; this image has not been booted on the tablet yet.

## Remaining userspace gap

The llama.cpp Snapdragon runtime (`ggml-hexagon`) reaches the NPU through the
bionic vendor `libcdsprpc.so`, which does not run on Fedora's glibc. The
upstream open userspace is [qualcomm/fastrpc](https://github.com/qualcomm/fastrpc)
(BSD-3): it builds `libcdsprpc.so` for glibc Linux, supports the upstream kernel
driver interface and searches `/usr/lib/rfsa/adsp` and `/usr/lib/dsp` for the
shell and skels. The image CI builds it best-effort and installs it when it
succeeds; the DSP inputs are installed under `/usr/lib/dsp/cdsp`.

Still missing for llama.cpp inference: a Linux build of `ggml-hexagon`, which
needs the Hexagon SDK (not publicly downloadable without registration) for its
HTP interface IDL. The prebuilt v73 HTP kernel (`libggml-htp-v73.so`) is in the
image, but the host backend must be rebuilt for glibc. Until then the kernel
exposes the CDSP and FastRPC, and the open userspace library can talk to it,
but no LLM runtime is ported.
