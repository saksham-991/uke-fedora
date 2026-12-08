# Hexagon v73 NPU inputs for Xiaomi Pad 7 / POCO Pad X1 (uke, SM7675)

Local evaluation inputs for the CDSP (compute DSP, Hexagon v73) on Uke.
The target is the CDSP FastRPC path used by the Hexagon LLM runtime; the
HTP skels are the DSP-side kernels.

## Provenance

- `firmware/cdsp*`: read from the tablet's stock `OS3.0.304.0.WOZMIXM`
  firmware partition (`/vendor/firmware_mnt/image/`) on 2026-12-09. These are
  Qualcomm-signed images; the secure world authenticates them through PAS.
- `dsp/cdsp/*`: read from the tablet's `dsp` partition
  (`/vendor/dsp/cdsp/`) on 2026-12-09.
- `dsp/libQnnHtpV73Skel.so`, `dsp/libSnpeHtpV73Skel.so`: read from
  `/vendor/lib/rfsa/adsp/` on 2026-12-09.
- `dsp/libggml-htp-v73.so`: ggml Hexagon HTP kernel from the llama.cpp
  Snapdragon runtime (`libggml-htp-v73.so`), built for Hexagon v73.

All files are hashed in `BLOBS.sha256`; check with `sha256sum -c BLOBS.sha256`.
Redistribution has not been reviewed. These are OEM inputs for a local
evaluation image, not a public firmware admission.

## Layout in the installed image

| Host path | Purpose |
| --- | --- |
| `/usr/lib/firmware/cdsp.mdt`, `cdsp.b*` | CDSP PAS firmware (remoteproc) |
| `/usr/lib/firmware/cdsp_dtb.mdt`, `cdsp_dtb.b*` | CDSP DTB passed to the DSP |
| `/usr/share/uke-npu/dsp/cdsp/` | DSP library root served by hexagonrpcd |
| `/usr/lib/dsp/cdsp/` | DSP library root for the upstream FastRPC userspace |
| `/usr/share/uke-npu/dsp/cdsp/fastrpc_shell_unsigned_3` | unsigned-PD shell |
| `/usr/libexec/uke-hexagonrpcd` | FastRPC file/shell service (uke-ssc-fileservice) |
| `/usr/local/sbin/uke-npu` | bring-up helper (`status`, `start`, `shell`, `stop`) |

The kernel side comes from the Uke kernel tree: `qcom,cliffs-cdsp-pas`
remoteproc support, the CDSP FastRPC translation of the OEM adsprpc graph, and
the CDSP protection-domain entries in the PD mapper.

## Enable

The image installs a `modules-load.d` entry and a udev rule. At boot the CDSP
PAS driver starts the DSP from the signed firmware above, FastRPC creates
`/dev/fastrpc-cdsp`, and `uke-npu-shell.service` loads the unsigned-PD shell.

```sh
uke-npu status
uke-npu start
journalctl -u uke-npu-shell.service
dmesg | grep -iE 'cdsp|fastrpc|q6v5'
```

## Kernel modules from userspace

The kernel is built without module signature enforcement
(`CONFIG_MODULE_SIG_FORCE` unset, forced integrity lockdown removed), so a
module with a matching vermagic loads:

```sh
sudo modprobe my_module
sudo insmod ./my_module.ko
sudo rmmod my_module
```

Check the ABI before loading: `modinfo ./my_module.ko | grep vermagic` must
match `uname -r`.
