# llama.cpp Snapdragon runtime for Uke

Filled by `ci: build the Linux ggml-hexagon backend in the Snapdragon
toolchain` from the `llama-hexagon-linux` GitHub Actions artifact.

- `bin/`: `llama-server`, `llama-cli`, `llama-bench` built for aarch64 Linux
  with the `ggml-hexagon` backend.
- `lib/`: the matching `libggml-hexagon.so`, `libggml-htp-v73.so` and the other
  llama.cpp shared libraries.

Built from ggml-org/llama.cpp commit
`b54752df40e4d8e53d34ef5a598336b4e4871d39` inside the public
`ghcr.io/snapdragon-toolchain/arm64-linux:v0.8` container, which carries the
Hexagon SDK. The image installs `bin/*` into `/usr/local/bin` and `lib/*` into
`/usr/lib64`.

Run on the tablet after booting an image with the NPU kernel:

```sh
llama-server -m model.gguf --device HTP0 -ngl 99
```
