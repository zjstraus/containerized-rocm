# Containerized ROCm llama.cpp

Build definitions and helpers for:
 * [llama.cpp](https://github.com/ggml-org/llama.cpp) -> [community RDNA patches](https://github.com/stew675/llama-cpp-rdna-boosts.git) -> ROCm -> docker 
 * [audio.cpp](https://github.com/0xShug0/audio.cpp) -> ROCm -> docker 
 * [stable-diffusion.cpp](https://github.com/leejet/stable-diffusion.cpp) -> ROCm -> docker 
 * [fizgig](https://github.com/shootthesound/Fizgig) -> optimized torch -> ROCm -> docker 
 * ComfyUI -> optimized torch -> on ROCm -> in docker

for running on a local workstation.

## Scripts
* `make` - Builds the docker images if needed, outputs the references on STDOUT. Run `make help` for targets and variables.
* `download-hf.sh` - Runs the llamacpp image to pre-download an image from HuggingFace

## Requirements

- A machine with an AMD GPU that is supported by ROCm.
- The ROCm drivers and `rocminfo` installed on the host (used for auto-detection).
- Docker installed and runnable.

## Notes
- The image makes no attempt to be small, but is split into a multistage build to cache better if you're churning versions
- The images are per-GPU-target, and assumes there's only one flavor of hardware present
