#!/usr/bin/env bash
# Usage: tabbyAPI.sh [config-suffix]
#   tabbyAPI.sh            -> tabbyapi-config.yml
#   tabbyAPI.sh qwen4      -> tabbyapi-config-qwen4.yml
#   tabbyAPI.sh daisy      -> tabbyapi-config-daisy.yml
#   tabbyAPI.sh muse       -> tabbyapi-config-muse.yml
#   tabbyAPI.sh muse-5.0   -> tabbyapi-config-muse-5.0.yml (5.0 bpw A/B variant)

CONFIG_SUFFIX=${1:-}
if [ -n "$CONFIG_SUFFIX" ]; then
  CONFIG_FILE="tabbyapi-config-${CONFIG_SUFFIX}.yml"
else
  CONFIG_FILE="tabbyapi-config.yml"
fi

HTTP_PORT="28080"
SCRIPT_DIR=$(dirname "$0")
IMAGE_VERSION=cu13
LLAMA_IMAGE=ghcr.io/theroyallab/tabbyapi:${IMAGE_VERSION}
HUGGING_FACE_CACHE_DIR=${SCRIPT_DIR}/models/huggingface
MODELS_DIR=${SCRIPT_DIR}/models-exl3
CONFIG_PATH="${MODELS_DIR}/${CONFIG_FILE}"
mkdir -p "${HUGGING_FACE_CACHE_DIR}"

# ExLlamaV3 engine env vars. EXL3_MOE_CPU_SLOTS=8: +22% decode measured on the
# same MoE arch class (Qwen3.8-Flash-Next, tabbyAPI issue #477: 20.3 -> 24.7 T/s);
# only affects the CPU-MoE worker, inert for dense models.
EXL3_ENV=""
if [ "$CONFIG_SUFFIX" = "qwen4" ]; then
  EXL3_ENV="--env EXL3_MOE_CPU_SLOTS=8"
fi

if [ ! -f "${CONFIG_PATH}" ]; then
  echo "error: config not found: ${CONFIG_PATH}" >&2
  echo "available configs:" >&2
  ls -1 "${SCRIPT_DIR}"/tabbyapi-config*.yml >&2
  exit 1
fi

podman run --network llama --rm --name tabbyapi \
  --log-driver none \
  -p ${HTTP_PORT}:5000 \
  -v "${MODELS_DIR}":/models \
  -v "${CONFIG_PATH}":/app/config.yml:ro \
  -v "${HUGGING_FACE_CACHE_DIR}":/root/.cache/huggingface \
  --device nvidia.com/gpu=0 \
  --shm-size 8g \
  --ulimit memlock=-1 \
  ${EXL3_ENV} \
  ${LLAMA_IMAGE}

