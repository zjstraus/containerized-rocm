#!/usr/bin/env bash
set -e

usage() {
  cat >&2 <<EOF
Usage: $0 [options]

Ensures the ROCm llama.cpp and ComfyUI Docker images exist (building if necessary)
and prints the image references to stdout.

Options:
  -h, --help    Show this help and exit.

Environment:
  AMD_GFX_TARGET       GPU target to build for (e.g. gfx1101). If unset, the
                       target is detected from 'rocminfo' on the local machine.
  LLAMACPP_TAG         llama.cpp build tag (defaults to something recent as of the last update to this script).
  LLAMACPP_BOOSTS_TAG  llama-cpp-rdna-boosts target tag (defaults to latest compatible with LLAMACPP_TAG)
  AUDIOCPP_TAG         audio.cpp build tag (defaults to something recent as of the last update to this script).
  STABLEDIFFUSIONCPP_TAG stable-diffusion.cpp tag (defaults to something recent as of the last update to this script).
  COMFYUI_TAG          ComfyUI build tag (defaults to whatever was latest on the last update of this script).
  ROCM_VERSION         ROCm version to install in the base image (defaults to 10.1).

Output:
  The image reference 'zjstraus-rocm-<target>-<program>-<tag>' is written to stdout;
  all diagnostics and build logs go to stderr.
EOF
}

case "${1:-}" in
  -h|--help|help)
    usage
    exit 0
    ;;
  "")
    : ;;
  *)
    echo "error: unexpected argument: $1" >&2
    usage
    exit 2
    ;;
esac

if [[ -z "$AMD_GFX_TARGET" ]]; then
  if rocinfo_output=$(rocminfo 2>/dev/null); then
    echo "Using rocminfo to detect local hardware" >&2

    regex="Name:[[:blank:]]+(gfx[[:digit:]]+)"
    if [[ "$rocinfo_output" =~ $regex ]]; then
      AMD_GFX_TARGET="${BASH_REMATCH[1]}"
    else
      echo "could not parse rocminfo output for a 'Name: gfxXXXX' line" >&2
      exit 1
    fi
  else
     echo "rocminfo not found, cannot detect GPU model" >&2
     echo "Manually override by setting AMD_GFX_TARGET" >&2
     exit 1
  fi
else
  echo "using external AMD_GFX_TARGET" >&2
fi
echo "Image will target $AMD_GFX_TARGET" >&2

if [[ -z "$LLAMACPP_TAG" ]]; then
  LLAMACPP_TAG=6a72ead8115d17ffe8d37bd32d49cd1135548f96
fi
echo "Image will build llama.cpp $LLAMACPP_TAG" >&2
if [[ -z "$LLAMACPP_BOOSTS_TAG" ]]; then
  LLAMACPP_BOOSTS_TAG=v20-6a72ead81-r582
fi
echo "Image will build llama-cpp-rdna-boosts $LLAMACPP_BOOSTS_TAG" >&2

if [[ -z "$AUDIOCPP_TAG" ]]; then
  AUDIOCPP_TAG=v0.9.5
fi
echo "Image will build audio.cpp $AUDIOCPP_TAG" >&2

if [[ -z "$STABLEDIFFUSIONCPP_TAG" ]]; then
  STABLEDIFFUSIONCPP_TAG=master-1260-4aaf34b
fi
echo "Image will build stable-diffusion.cpp $STABLEDIFFUSIONCPP_TAG" >&2

if [[ -z "$COMFYUI_TAG" ]]; then
  COMFYUI_TAG=v0.45.3
fi
echo "Image will build comfyui $COMFYUI_TAG" >&2

if [[ -z "$FIZGIG_TAG" ]]; then
  FIZGIG_TAG=v8.9.6
fi
echo "Image will build fizgig $FIZGIG_TAG" >&2

if [[ -z "$ROCM_VERSION" ]]; then
  ROCM_VERSION=10.2
fi
echo "Image will install ROCm $ROCM_VERSION" >&2

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"

ROOT_IMAGE="zjstraus-rocm-$ROCM_VERSION-$AMD_GFX_TARGET"
if docker image inspect "$ROOT_IMAGE" &> /dev/null; then
  echo "Docker image $ROOT_IMAGE already exists" >&2
else
  echo "Building docker image $ROOT_IMAGE" >&2
  docker build --progress=plain --build-arg "AMDGPU_TARGET=$AMD_GFX_TARGET" --build-arg "ROCM_VERSION=$ROCM_VERSION" -t "$ROOT_IMAGE" -f "$SCRIPT_DIR/docker/Dockerfile.rocmbase" "$SCRIPT_DIR/docker/" >&2
fi

TORCH_IMAGE="zjstraus-rocm-$ROCM_VERSION-$AMD_GFX_TARGET-torch"
if docker image inspect "$TORCH_IMAGE" &> /dev/null; then
  echo "Docker image $TORCH_IMAGE already exists" >&2
else
  echo "Building docker image $TORCH_IMAGE" >&2
  docker build --progress=plain --build-arg "ROCM_BASE_IMAGE=${ROOT_IMAGE}" --build-arg "AMDGPU_TARGET=$AMD_GFX_TARGET" --build-arg "ROCM_VERSION=$ROCM_VERSION" -t "$TORCH_IMAGE" -f "$SCRIPT_DIR/docker/Dockerfile.torch" "$SCRIPT_DIR/docker/" >&2
fi

COMFYUI_IMAGE="$ROOT_IMAGE-comfyui-$COMFYUI_TAG"
if docker image inspect "$COMFYUI_IMAGE" &> /dev/null; then
  echo "Docker image $COMFYUI_IMAGE already exists" >&2
else
  echo "Building docker image $COMFYUI_IMAGE" >&2
  docker build --progress=plain --build-arg "TORCH_BASE_IMAGE=${TORCH_IMAGE}" --build-arg "AMDGPU_TARGET=$AMD_GFX_TARGET" --build-arg "COMFYUI_BUILD=$COMFYUI_TAG" -t "$COMFYUI_IMAGE" -f "$SCRIPT_DIR/docker/Dockerfile.comfyui" "$SCRIPT_DIR/docker/" >&2
fi

FIZGIG_IMAGE="$ROOT_IMAGE-fizgig-$FIZGIG_TAG"
if docker image inspect "$FIZGIG_IMAGE" &> /dev/null; then
  echo "Docker image $FIZGIG_IMAGE already exists" >&2
else
  echo "Building docker image $FIZGIG_IMAGE" >&2
  docker build --progress=plain --build-arg "TORCH_BASE_IMAGE=${TORCH_IMAGE}" --build-arg "AMDGPU_TARGET=$AMD_GFX_TARGET" --build-arg "COMFYUI_BUILD=$COMFYUI_TAG" -t "$FIZGIG_IMAGE" -f "$SCRIPT_DIR/docker/Dockerfile.fizgig" "$SCRIPT_DIR/docker/" >&2
fi

LLAMACPP_IMAGE="$ROOT_IMAGE-llamacpp-$LLAMACPP_TAG"
if docker image inspect "$LLAMACPP_IMAGE" &> /dev/null; then
  echo "Docker image $LLAMACPP_IMAGE already exists" >&2
else
  echo "Building docker image $LLAMACPP_IMAGE" >&2
  docker build --progress=plain --build-arg "ROCM_BASE_IMAGE=${ROOT_IMAGE}" --build-arg "AMDGPU_TARGET=$AMD_GFX_TARGET" --build-arg "LLAMACPP_BUILD=$LLAMACPP_TAG" --build-arg "LLAMACPP_BOOSTS=$LLAMACPP_BOOSTS_TAG" -t "$LLAMACPP_IMAGE" -f "$SCRIPT_DIR/docker/Dockerfile.llamacpp" "$SCRIPT_DIR/docker/" >&2
fi

AUDIOCPP_IMAGE="$ROOT_IMAGE-audiocpp-$AUDIOCPP_TAG"
if docker image inspect "$AUDIOCPP_IMAGE" &> /dev/null; then
  echo "Docker image $AUDIOCPP_IMAGE already exists" >&2
else
  echo "Building docker image $AUDIOCPP_IMAGE" >&2
  docker build --progress=plain --build-arg "ROCM_BASE_IMAGE=${ROOT_IMAGE}" --build-arg "AMDGPU_TARGET=$AMD_GFX_TARGET" --build-arg "AUDIOCPP_BUILD=$AUDIOCPP_TAG" -t "$AUDIOCPP_IMAGE" -f "$SCRIPT_DIR/docker/Dockerfile.audiocpp" "$SCRIPT_DIR/docker/" >&2
fi

STABLEDIFFUSIONCPP_IMAGE="$ROOT_IMAGE-stablediffusioncpp-$STABLEDIFFUSIONCPP_TAG"
if docker image inspect "$STABLEDIFFUSIONCPP_IMAGE" &> /dev/null; then
  echo "Docker image $STABLEDIFFUSIONCPP_IMAGE already exists" >&2
else
  echo "Building docker image $STABLEDIFFUSIONCPP_IMAGE" >&2
  docker build --progress=plain --build-arg "ROCM_BASE_IMAGE=${ROOT_IMAGE}" --build-arg "AMDGPU_TARGET=$AMD_GFX_TARGET" --build-arg "STABLEDIFFUSIONCPP_BUILD=$STABLEDIFFUSIONCPP_TAG" -t "$STABLEDIFFUSIONCPP_IMAGE" -f "$SCRIPT_DIR/docker/Dockerfile.stablediffusioncpp" "$SCRIPT_DIR/docker/" >&2
fi

echo "$COMFYUI_IMAGE"
echo "$AUDIOCPP_IMAGE"
echo "$STABLEDIFFUSIONCPP_IMAGE"
echo "$LLAMACPP_IMAGE"
