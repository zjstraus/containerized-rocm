#!/bin/bash
set -e

# Build largely based on the AUR build for llama.cpp-hpp

if [[ -f "gpu-target-cmake-flags/$AMDGPU_TARGET" ]]; then
  echo "Loading additional per-target cmake flags"
  mapfile -t override_options < "gpu-target-cmake-flags/$AMDGPU_TARGET"
  echo "Additional flags:" "${override_options[@]}"
fi

pushd audio.cpp

HIP_PATH="$(hipconfig -R)"
HIPCXX="$(hipconfig -l)/amdclang"
HIP_PLATFORM=amd

export HIP_PATH
export HIPCXX
export HIP_PLATFORM

static_options=(
  -B build_hip
  -DAUDIOCPP_DEPLOYMENT_BUILD=ON
  -DENGINE_ENABLE_HIP=ON
  -DGPU_TARGETS="$AMDGPU_TARGET"
  -DCMAKE_C_COMPILER="$(hipconfig -l)/clang"
  -DCMAKE_CXX_COMPILER="$(hipconfig -l)/clang++"
  -DCMAKE_BUILD_TYPE=Release
  -DCMAKE_INSTALL_PREFIX='/usr'
  -DAUDIOCPP_BUILD_NATIVE_MODEL_MANAGER=ON
#  -DGGML_ALL_WARNINGS=OFF
#  -DGGML_ALL_WARNINGS_3RD_PARTY=OFF
#  -DGGML_BUILD_EXAMPLES=OFF
#  -DGGML_BUILD_TESTS=OFF
#  -DGGML_LTO=ON
#  -DGGML_RPC=ON
#  -DGGML_HIP_GRAPHS=ON
#  -DHIP_PLATFORM="$HIP_PLATFORM"
#  -DGGML_NATIVE=ON
#  -DGGML_CUDA_FA_QUANTS=all
#  -DGGML_HIP_ROCWMMA_FATTN=ON
  -Wno-dev
)
cmake_options=("${static_options[@]}" "${override_options[@]}")
echo "cmake flags:" "${cmake_options[@]}"

cmake "${cmake_options[@]}"
cmake --build build_hip -- -j 8
cmake --install build_hip
