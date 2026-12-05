#!/usr/bin/env bash
# À lancer sur le nœud de connexion de TamIA (les nœuds de calcul n'ont pas Internet).
# usage: prefetch.sh <modèle> [<modèle> ...]
set -eu
# HF_TOKEN : le jeu de données graalul/COLE est privé (lu depuis ~/.cache/huggingface/token par défaut).
export HF_TOKEN=${HF_TOKEN:-$(cat ~/.cache/huggingface/token 2>/dev/null || true)}
export HF_HOME=/project/aip-richy/davebul/cole/hf
mkdir -p "$HF_HOME"
source "${COLE_VENV:-$SCRATCH/cole/venv}/bin/activate"
python - "$@" <<'PY'
import sys
from huggingface_hub import snapshot_download
snapshot_download("graalul/COLE", repo_type="dataset")
from datasets import get_dataset_config_names, load_dataset
for config in get_dataset_config_names("graalul/COLE"):  # cache hors ligne de chaque tâche
    load_dataset("graalul/COLE", name=config, split="test")
import evaluate
for metric in ("accuracy", "f1", "pearsonr"):  # mis en cache : les nœuds de calcul n'ont pas Internet
    evaluate.load(metric)
from huggingface_hub import list_repo_files
for model in sys.argv[1:]:
    patterns = ["*.json", "*.safetensors", "*.model", "*.txt", "*.jinja", "*.tiktoken"]
    if not any(f.endswith(".safetensors") for f in list_repo_files(model)):
        patterns.append("*.bin")  # certains dépôts (ex. BioMistral) n'ont que des poids .bin
    snapshot_download(model, allow_patterns=patterns)
    print("ok", model)
PY
