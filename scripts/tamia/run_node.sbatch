#!/usr/bin/env bash
#SBATCH --account=aip-richy
#SBATCH --partition=gpubase_bynode_b3
#SBATCH --nodes=1
#SBATCH --gpus-per-node=4
#SBATCH --mem=0
#SBATCH --cpus-per-task=48
#SBATCH --time=24:00:00
#SBATCH --job-name=cole-spec
#SBATCH --output=%x-%j.out
# usage: [COLE_VENV=$SCRATCH/cole/venv-qwen4] sbatch run_node.sbatch "<tâches ou vide>" modèle0 modèle1 ... modèleN
# File d'attente : 4 GPU, un modèle par GPU, en parallèle. Quand un GPU finit son modèle, il prend le
# suivant ; on peut donc passer plus de 4 modèles dans un même job (le nœud entier est réservé de toute façon).
# tâches = ex. "mms" ou la liste des 23 autres ; vide = les 24.
# COLE_DIR : copie de travail du dépôt (radar : worktree à la branche de la PR) ; défaut : le clone partagé.
# HF_HOME : cache HF (défaut /project ; mettre /scratch pour les gros modèles). COLE_NGPU : nombre de GPU (défaut 4).
# COLE_GPUS_PER_MODEL : GPU par modèle (défaut 1). Les modèles de plus de ~70 Go de poids (ex. 119B en FP8)
# ne tiennent pas sur un H100 : mettre 2 (device_map="sequential" déborde sur le GPU suivant).
# Sorties : results/<job>/gpu<G>-m<i>/ et results/<job>/gpu<G>-m<i>.log (i = rang du modèle dans la liste).
set -u
TASKS=$1; shift
MODELS=("$@")
NGPU=${COLE_NGPU:-4}
GPM=${COLE_GPUS_PER_MODEL:-1}
NWORKERS=$((NGPU / GPM))
[ "$NWORKERS" -lt 1 ] && NWORKERS=1
[ "${#MODELS[@]}" -lt "$NWORKERS" ] && NWORKERS=${#MODELS[@]}
export HF_HOME=${HF_HOME:-/project/aip-richy/davebul/cole/hf} HF_HUB_OFFLINE=1 HF_DATASETS_OFFLINE=1 HF_EVALUATE_OFFLINE=1
export WANDB_MODE=offline TOKENIZERS_PARALLELISM=false
source "${COLE_VENV:-$SCRATCH/cole/venv}/bin/activate"
cd "${COLE_DIR:-/project/aip-richy/davebul/cole/COLE}"
export PYTHONPATH=$PWD
RES=results/${SLURM_JOB_ID:-local}
mkdir -p "$RES"
COMPTEUR=$(mktemp)
echo 0 > "$COMPTEUR"

# Rang du prochain modèle à traiter (atomique entre les workers).
suivant() {
  flock "$COMPTEUR" bash -c 'n=$(cat "$1"); echo $((n+1)) > "$1"; echo "$n"' _ "$COMPTEUR"
}

worker() {
  local w=$1 i gpu gpus=""
  for ((gpu = w * GPM; gpu < (w + 1) * GPM; gpu++)); do gpus+="${gpus:+,}$gpu"; done
  while :; do
    i=$(suivant)
    [ "$i" -ge "${#MODELS[@]}" ] && break
    local out="$RES/gpu${gpus//,/+}-m$i"
    mkdir -p "$out"
    ( cd "$out" && CUDA_VISIBLE_DEVICES=$gpus python -m cole.evaluation.evaluation_pipeline \
        --tasks_group cole --models_name "${MODELS[$i]}" ${TASKS:+--tasks "$TASKS"} --batch_size 32 \
        > "../gpu${gpus//,/+}-m$i.log" 2>&1 )
  done
}

for ((w = 0; w < NWORKERS; w++)); do worker "$w" & done
wait
rm -f "$COMPTEUR"
