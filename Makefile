# Build the ROCm Docker images.
#
# The default target, `all`, builds every image and prints the
# ComfyUI, audio.cpp, stable-diffusion.cpp, and llama.cpp image
# references to stdout. All diagnostics and build logs go to stderr.
# Run `make help` for the full usage text.
#
# Override any setting from the environment or the make command line,
# for example: make AMD_GFX_TARGET=gfx1101 LLAMACPP_TAG=<tag>

SHELL := /bin/sh

.PHONY: all help announce rocmbase torch comfyui fizgig llamacpp audiocpp stablediffusioncpp
.DEFAULT_GOAL := all

ROOT_DIR := $(patsubst %/,%,$(dir $(abspath $(firstword $(MAKEFILE_LIST)))))
DOCKER_DIR := $(ROOT_DIR)/docker

LLAMACPP_TAG ?= 6a72ead8115d17ffe8d37bd32d49cd1135548f96
LLAMACPP_BOOSTS_TAG ?= v20-6a72ead81-r626
AUDIOCPP_TAG ?= v0.9.9
STABLEDIFFUSIONCPP_TAG ?= master-1288-addada6
COMFYUI_TAG ?= v0.49.3
FIZGIG_TAG ?= v9.9.8
ROCM_VERSION ?= 10.2

# Detect the GPU target from rocminfo only when a build target is
# requested and AMD_GFX_TARGET is not set. `make help` must work on
# machines without rocminfo.
ifneq ($(filter help,$(MAKECMDGOALS)),)
else ifeq ($(strip $(AMD_GFX_TARGET)),)
AMD_GFX_TARGET := $(shell rocminfo 2>/dev/null | sed -n 's/.*Name:[[:blank:]]*\(gfx[0-9][0-9]*\).*/\1/p' | head -n 1)
ifeq ($(AMD_GFX_TARGET),)
$(error AMD_GFX_TARGET is not set and rocminfo did not report a gfx target. Set AMD_GFX_TARGET and retry.)
endif
endif

ROOT_IMAGE := zjstraus-rocm-$(ROCM_VERSION)-$(AMD_GFX_TARGET)
TORCH_IMAGE := $(ROOT_IMAGE)-torch
COMFYUI_IMAGE := $(ROOT_IMAGE)-comfyui-$(COMFYUI_TAG)
FIZGIG_IMAGE := $(ROOT_IMAGE)-fizgig-$(FIZGIG_TAG)
LLAMACPP_IMAGE := $(ROOT_IMAGE)-llamacpp-$(LLAMACPP_TAG)
AUDIOCPP_IMAGE := $(ROOT_IMAGE)-audiocpp-$(AUDIOCPP_TAG)
STABLEDIFFUSIONCPP_IMAGE := $(ROOT_IMAGE)-stablediffusioncpp-$(STABLEDIFFUSIONCPP_TAG)

all: rocmbase torch comfyui fizgig llamacpp audiocpp stablediffusioncpp
	@echo "$(COMFYUI_IMAGE)"
	@echo "$(AUDIOCPP_IMAGE)"
	@echo "$(STABLEDIFFUSIONCPP_IMAGE)"
	@echo "$(LLAMACPP_IMAGE)"

help:
	@printf '%s\n' \
		'Usage: make [target] [VARIABLE=value ...]' \
		'' \
		'Builds the ROCm Docker images if needed and, for the default' \
		'target, prints the image references to stdout.' \
		'' \
		'Targets:' \
		'  all (default)   Build every image and print the ComfyUI,' \
		'                 audio.cpp, stable-diffusion.cpp, and' \
		'                 llama.cpp image references.' \
		'  rocmbase        Build the ROCm base image.' \
		'  torch           Build the PyTorch image.' \
		'  comfyui         Build the ComfyUI image.' \
		'  fizgig          Build the Fizgig image.' \
		'  llamacpp        Build the llama.cpp image.' \
		'  audiocpp        Build the audio.cpp image.' \
		'  stablediffusioncpp' \
		'                 Build the stable-diffusion.cpp image.' \
		'  help            Show this help and exit.' \
		'' \
		'Variables (set in the environment or on the command line):' \
		'  AMD_GFX_TARGET       GPU target, e.g. gfx1101. If unset, the' \
		'                       target is detected from rocminfo.' \
		'  LLAMACPP_TAG         llama.cpp build tag.' \
		'  LLAMACPP_BOOSTS_TAG  llama-cpp-rdna-boosts tag.' \
		'  AUDIOCPP_TAG         audio.cpp build tag.' \
		'  STABLEDIFFUSIONCPP_TAG  stable-diffusion.cpp tag.' \
		'  COMFYUI_TAG          ComfyUI build tag.' \
		'  FIZGIG_TAG           Fizgig image tag.' \
		'  ROCM_VERSION         ROCm version for the base image.' \
		'' \
		'Output:' \
		"  The image references are written to stdout; all diagnostics" \
		'  and build logs go to stderr.'

announce:
	@printf '%s\n' \
		"Image will target $(AMD_GFX_TARGET)" \
		"Image will build llama.cpp $(LLAMACPP_TAG)" \
		"Image will build llama-cpp-rdna-boosts $(LLAMACPP_BOOSTS_TAG)" \
		"Image will build audio.cpp $(AUDIOCPP_TAG)" \
		"Image will build stable-diffusion.cpp $(STABLEDIFFUSIONCPP_TAG)" \
		"Image will build comfyui $(COMFYUI_TAG)" \
		"Image will build fizgig $(FIZGIG_TAG)" \
		"Image will install ROCm $(ROCM_VERSION)" >&2

rocmbase: announce
	@if docker image inspect "$(ROOT_IMAGE)" >/dev/null 2>&1; then \
		echo "Docker image $(ROOT_IMAGE) already exists" >&2; \
	else \
		echo "Building docker image $(ROOT_IMAGE)" >&2; \
		docker build --progress=plain \
			--build-arg "AMDGPU_TARGET=$(AMD_GFX_TARGET)" \
			--build-arg "ROCM_VERSION=$(ROCM_VERSION)" \
			-t "$(ROOT_IMAGE)" \
			-f "$(DOCKER_DIR)/Dockerfile.rocmbase" \
			"$(DOCKER_DIR)" >&2; \
	fi

torch: rocmbase
	@if docker image inspect "$(TORCH_IMAGE)" >/dev/null 2>&1; then \
		echo "Docker image $(TORCH_IMAGE) already exists" >&2; \
	else \
		echo "Building docker image $(TORCH_IMAGE)" >&2; \
		docker build --progress=plain \
			--build-arg "ROCM_BASE_IMAGE=$(ROOT_IMAGE)" \
			--build-arg "AMDGPU_TARGET=$(AMD_GFX_TARGET)" \
			--build-arg "ROCM_VERSION=$(ROCM_VERSION)" \
			-t "$(TORCH_IMAGE)" \
			-f "$(DOCKER_DIR)/Dockerfile.torch" \
			"$(DOCKER_DIR)" >&2; \
	fi

comfyui: torch
	@if docker image inspect "$(COMFYUI_IMAGE)" >/dev/null 2>&1; then \
		echo "Docker image $(COMFYUI_IMAGE) already exists" >&2; \
	else \
		echo "Building docker image $(COMFYUI_IMAGE)" >&2; \
		docker build --progress=plain \
			--build-arg "TORCH_BASE_IMAGE=$(TORCH_IMAGE)" \
			--build-arg "AMDGPU_TARGET=$(AMD_GFX_TARGET)" \
			--build-arg "COMFYUI_BUILD=$(COMFYUI_TAG)" \
			-t "$(COMFYUI_IMAGE)" \
			-f "$(DOCKER_DIR)/Dockerfile.comfyui" \
			"$(DOCKER_DIR)" >&2; \
	fi

# Preserve the script behavior: Dockerfile.fizgig reads COMFYUI_BUILD
# in its ADD instruction, so pass COMFYUI_TAG here. FIZGIG_TAG only
# names the resulting image. Fix Dockerfile.fizgig before changing
# this target to use FIZGIG_BUILD.
fizgig: torch
	@if docker image inspect "$(FIZGIG_IMAGE)" >/dev/null 2>&1; then \
		echo "Docker image $(FIZGIG_IMAGE) already exists" >&2; \
	else \
		echo "Building docker image $(FIZGIG_IMAGE)" >&2; \
		docker build --progress=plain \
			--build-arg "TORCH_BASE_IMAGE=$(TORCH_IMAGE)" \
			--build-arg "AMDGPU_TARGET=$(AMD_GFX_TARGET)" \
			--build-arg "COMFYUI_BUILD=$(COMFYUI_TAG)" \
			-t "$(FIZGIG_IMAGE)" \
			-f "$(DOCKER_DIR)/Dockerfile.fizgig" \
			"$(DOCKER_DIR)" >&2; \
	fi

llamacpp: rocmbase
	@if docker image inspect "$(LLAMACPP_IMAGE)" >/dev/null 2>&1; then \
		echo "Docker image $(LLAMACPP_IMAGE) already exists" >&2; \
	else \
		echo "Building docker image $(LLAMACPP_IMAGE)" >&2; \
		docker build --progress=plain \
			--build-arg "ROCM_BASE_IMAGE=$(ROOT_IMAGE)" \
			--build-arg "AMDGPU_TARGET=$(AMD_GFX_TARGET)" \
			--build-arg "LLAMACPP_BUILD=$(LLAMACPP_TAG)" \
			--build-arg "LLAMACPP_BOOSTS=$(LLAMACPP_BOOSTS_TAG)" \
			-t "$(LLAMACPP_IMAGE)" \
			-f "$(DOCKER_DIR)/Dockerfile.llamacpp" \
			"$(DOCKER_DIR)" >&2; \
	fi

audiocpp: rocmbase
	@if docker image inspect "$(AUDIOCPP_IMAGE)" >/dev/null 2>&1; then \
		echo "Docker image $(AUDIOCPP_IMAGE) already exists" >&2; \
	else \
		echo "Building docker image $(AUDIOCPP_IMAGE)" >&2; \
		docker build --progress=plain \
			--build-arg "ROCM_BASE_IMAGE=$(ROOT_IMAGE)" \
			--build-arg "AMDGPU_TARGET=$(AMD_GFX_TARGET)" \
			--build-arg "AUDIOCPP_BUILD=$(AUDIOCPP_TAG)" \
			-t "$(AUDIOCPP_IMAGE)" \
			-f "$(DOCKER_DIR)/Dockerfile.audiocpp" \
			"$(DOCKER_DIR)" >&2; \
	fi

stablediffusioncpp: rocmbase
	@if docker image inspect "$(STABLEDIFFUSIONCPP_IMAGE)" >/dev/null 2>&1; then \
		echo "Docker image $(STABLEDIFFUSIONCPP_IMAGE) already exists" >&2; \
	else \
		echo "Building docker image $(STABLEDIFFUSIONCPP_IMAGE)" >&2; \
		docker build --progress=plain \
			--build-arg "ROCM_BASE_IMAGE=$(ROOT_IMAGE)" \
			--build-arg "AMDGPU_TARGET=$(AMD_GFX_TARGET)" \
			--build-arg "STABLEDIFFUSIONCPP_BUILD=$(STABLEDIFFUSIONCPP_TAG)" \
			-t "$(STABLEDIFFUSIONCPP_IMAGE)" \
			-f "$(DOCKER_DIR)/Dockerfile.stablediffusioncpp" \
			"$(DOCKER_DIR)" >&2; \
	fi
