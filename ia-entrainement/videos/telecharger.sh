#!/bin/bash
# Prépare la machine : bibliothèques, modèles (22 Go, plus 11 Go effacés après usage) et lecteur de poids. Les modèles vont dans $WAN (~/wan par défaut).
# Processeur avec AMX (Intel Sapphire Rapids ou plus récent) et 15 Go de mémoire. usage : telecharger.sh [python]
set -e
P=${1:-python3}; ICI=$(cd "$(dirname "$0")" && pwd); export WAN=${WAN:-$HOME/wan}; mkdir -p "$WAN/sorties" "$WAN/prog"
$P -m pip install torch diffusers==0.43.0 transformers==5.5.0 gguf==0.19.0 accelerate safetensors sentencepiece ftfy onnxruntime opencv-python-headless imageio imageio-ffmpeg pillow skia-python==144.1
gcc -O3 -march=sapphirerapids -shared -fPIC -o "$ICI/libq8.so" "$ICI/q8.c"
prendre() { local depot=$1 dossier=$2 f; shift 2; for f in "$@"; do mkdir -p "$WAN/$dossier/$(dirname "$f")"; curl -sS -L --fail --retry 5 -C - -o "$WAN/$dossier/$f" "https://huggingface.co/$depot/resolve/main/$f"; done; }
B=Wan-AI/Wan2.2-Animate-14B-Diffusers
prendre yzd-v/DWPose pose dw-ll_ucoco_384.onnx
prendre $B animate transformer/config.json vae/config.json vae/diffusion_pytorch_model.safetensors image_encoder/config.json image_encoder/model.safetensors image_processor/preprocessor_config.json
prendre QuantStack/Wan2.2-Animate-14B-GGUF animate Wan2.2-Animate-14B-Q8_0.gguf
prendre Mitroshenkov87/meais-mirror-realesr-animevideov3 agrandir realesr-animevideov3.pth       # l'agrandisseur (BSD-3), copie vérifiée
echo "b8a8376811077954d82ca3fcf476f1ac3da3e8a68a4f4d71363008000a18b75d  $WAN/agrandir/realesr-animevideov3.pth" | sha256sum -c -
prendre lightx2v/Autoencoders tae lighttaew2_1.safetensors       # le décodeur des aperçus (Apache 2.0)
curl -sS -L --fail --retry 5 -C - -o "$WAN/animate/lightx2v_I2V_14B_480p_cfg_step_distill_rank64_bf16.safetensors" https://huggingface.co/Kijai/WanVideo_comfy/resolve/main/Lightx2v/lightx2v_I2V_14B_480p_cfg_step_distill_rank64_bf16.safetensors
if [ ! -f "$WAN/consignes.safetensors" ]; then       # l'encodeur de texte (11 Go) ne sert qu'une fois
  prendre $B t5 text_encoder/config.json text_encoder/model.safetensors.index.json text_encoder/model-0000{1,2,3}-of-00003.safetensors tokenizer/special_tokens_map.json tokenizer/spiece.model tokenizer/tokenizer.json tokenizer/tokenizer_config.json
  $P "$ICI/consignes.py"
  echo "Consignes encodées : $WAN/t5 peut être effacé."
fi
