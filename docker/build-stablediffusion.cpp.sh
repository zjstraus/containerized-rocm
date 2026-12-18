#!/bin/bash
set -e

# Build largely based on the AUR build for llama.cpp-hpp

if [[ -f "gpu-target-cmake-flags/$AMDGPU_TARGET" ]]; then
  echo "Loading additional per-target cmake flags"
  mapfile -t override_options < "gpu-target-cmake-flags/$AMDGPU_TARGET"
  echo "Additional flags:" "${override_options[@]}"
fi

pushd stablediffusion.cpp

HIP_PATH="$(hipconfig -R)"
HIPCXX="$(hipconfig -l)/amdclang"
HIP_PLATFORM=amd

export HIP_PATH
export HIPCXX
export HIP_PLATFORM

static_options=(
  -DGPU_TARGETS="$AMDGPU_TARGET"
  -DCMAKE_C_COMPILER="$(hipconfig -l)/clang"
  -DCMAKE_CXX_COMPILER="$(hipconfig -l)/clang++"
  -DCMAKE_BUILD_TYPE=Release
  -DCMAKE_INSTALL_PREFIX='/usr'
  -DSD_SERVER_BUILD_FRONTEND=ON
  -G Ninja
  -B build-hip
  -DSD_HIPBLAS=ON
  -Wno-dev
)
cmake_options=("${static_options[@]}" "${override_options[@]}")
echo "cmake flags:" "${cmake_options[@]}"

cmake "${cmake_options[@]}"
cmake --build build-hip -- -j 8
cmake --install build-hip
