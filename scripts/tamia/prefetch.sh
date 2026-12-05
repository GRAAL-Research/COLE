#!/usr/bin/env bash
# À lancer sur le nœud de connexion de TamIA (les nœuds de calcul n'ont pas Internet).
# usage: prefetch.sh <modèle> [<modèle> ...]
set -eu
export HF_HOME=/project/aip-richy/davebul/cole/hf
mkdir -p "$HF_HOME"
source "${COLE_VENV:-$SCRATCH/cole/venv}/bin/activate"
python - "$@" <<'PY'
import sys
from huggingface_hub import snapshot_download
snapshot_download("graalul/COLE", repo_type="dataset")
import evaluate
for metric in ("accuracy", "f1", "pearsonr"):  # mis en cache : les nœuds de calcul n'ont pas Internet
    evaluate.load(metric)
for model in sys.argv[1:]:
    snapshot_download(model, allow_patterns=["*.json", "*.safetensors", "*.model", "*.txt", "*.jinja", "*.tiktoken"])
    print("ok", model)
PY
