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
# usage: [COLE_VENV=$SCRATCH/cole/venv-qwen4] sbatch run_node.sbatch "<tâches ou vide>" modèle0 modèle1 modèle2 modèle3
# Un modèle par GPU, en parallèle ; tâches = ex. "mms" ou la liste des 23 autres.
# COLE_DIR : copie de travail du dépôt (radar : worktree à la branche de la PR) ; défaut : le clone partagé.
set -u
TASKS=$1; shift
export HF_HOME=/project/aip-richy/davebul/cole/hf HF_HUB_OFFLINE=1 HF_DATASETS_OFFLINE=1 HF_EVALUATE_OFFLINE=1
export WANDB_MODE=offline TOKENIZERS_PARALLELISM=false
source "${COLE_VENV:-$SCRATCH/cole/venv}/bin/activate"
cd "${COLE_DIR:-/project/aip-richy/davebul/cole/COLE}"
export PYTHONPATH=$PWD
GPU=0
for MODEL in "$@"; do
  OUT=results/$SLURM_JOB_ID/gpu$GPU; mkdir -p "$OUT"
  ( cd "$OUT" && CUDA_VISIBLE_DEVICES=$GPU python -m cole.evaluation.evaluation_pipeline \
      --tasks_group cole --models_name "$MODEL" ${TASKS:+--tasks "$TASKS"} --batch_size 32 \
      > "../gpu$GPU.log" 2>&1 ) &
  GPU=$((GPU+1))
done
wait
