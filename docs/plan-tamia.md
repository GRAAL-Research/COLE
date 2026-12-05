# Plan TamIA : Qwen4 et modèles spécialisés

Objectif : évaluer sur TamIA les modèles récents et spécialisés (liste `specialized` de `predictions/all_llms.py`), sans urgence. caribou n'a plus de place disque.

## Contexte mesuré (5 décembre 2026)

- Compte `davebul`, allocations `aip-chgag196` (projet plein : 4 528 / 5 120 Gio) et `aip-richy` (25 / 500 Gio, **utiliser celui-ci**).
- `/scratch` : 236 Gio sur 2 048. `/home` : 19 Gio sur 25, trop plein pour les poids.
- Partitions GPU par nœud entier : `gpubase_bynode_b1` (3 h), `b2` (12 h), `b3` (24 h) ; nœuds de 4 H100 (40 nœuds en b3) ou de 8 H200 (9 nœuds). `gpubase_interac` : 6 h, pour les tests.
- Le nœud de connexion a accès à Internet ; les nœuds de calcul de l'Alliance n'en ont pas. Il faut donc **tout télécharger avant** (modèles, jeux de données `graalul/COLE`) et lancer avec `HF_HUB_OFFLINE=1 HF_DATASETS_OFFLINE=1`.

## Choix de méthode

- **Quantification 4 bits NF4**, comme tous les modèles HuggingFace du leaderboard : sinon les scores ne sont pas comparables.
- **Un modèle par GPU** : un job de nœud entier lance 4 modèles en parallèle (un par H100), un seul `sbatch` pour 4 modèles.
- **Fractionner par tâches** pour tenir dans 24 h et pour reprendre après un échec : groupe A = `mms` (63 190 exemples, près de la moitié), groupe B = les 23 autres tâches (option `--tasks`). Les résultats sont écrits seulement à la fin d'un run ; deux fichiers de métriques par modèle sont fusionnés par `scripts/aggregate_results.py`.
- **Fiche d'avancement** : `sacct` et les journaux tqdm (`Running evaluation for task`).

## Modèles et regroupement

| Nœud | GPU 0 | GPU 1 | GPU 2 | GPU 3 |
|---|---|---|---|---|
| 1 | Prelude-base (9 G) | BioMistral-7B | Fin-R1 (7,6 G) | SaulLM-7B-Instruct |
| 2 | FinanceGemma-E4B | Romulus-8B-Instruct (droit français) | Open-Insurance-LLM-8B | Reinsure-8B |
| 3 (test d'abord) | Qwen4-35B-A3B | MedGemma-2-26B-A4B | MedGemma-2-E4B | MedGemma-27B-text |
| 4 | Fin-o1-8B | (libre) | | |

Chaque modèle sur 2 jobs (A : `mms`, B : le reste), donc 8 à 10 jobs de nœud au total, en `gpubase_bynode_b3`.

## À faire avant le premier job

1. **Licences Hugging Face** (David, avec son compte) : `google/medgemma-2-26B-A4B-it`, `google/medgemma-2-E4B-it`, `google/medgemma-27b-text-it`, `TheFinAI/Fin-o1-8B`. Sans cela, le téléchargement est refusé (403).
2. **Environnement** (nœud de connexion, `/project/aip-richy/davebul/cole/`) : venv avec `transformers` 5.17, `unsloth`, `bitsandbytes`, comme caribou ; **un second venv avec `transformers` ≥ 5.26 pour Qwen4** (type `qwen4_moe`).
3. **Préchargement** : `scripts/tamia/prefetch.sh` (modèles dans `/project/aip-richy/davebul/cole/hf`, jeu de données `graalul/COLE`).
4. **Test en `gpubase_interac`** (6 h) : 5 exemples par tâche sur Qwen4, avant de lancer le nœud 3.

## Risques

- **Qwen4-35B-A3B** : poids BF16 d'environ 114 Go ; quantification 4 bits des experts du MoE non vérifiée ; la version FP8 demande des noyaux FP8. À trancher pendant le test : 4 bits sur 1 GPU ou BF16 sur 2 GPU (80 Go chacun).
- **Gemma 4 / MedGemma 2** : besoin des correctifs du chargeur déjà fusionnés (tokenizer simple, `logits_to_keep`).
- **Modèles de base** (Prelude-base, BioMistral) : scores génératifs possiblement bas ; ce n'est pas un défaut du pipeline.
- **Quota `/project/aip-richy`** : 500 Gio ; supprimer chaque modèle après son job.
- **Crédits** : la consommation GPU est comptée sur la priorité d'équité de `aip-richy` ; vérifier avec `sshare` avant les nœuds 3 et 4.

## Estimation de durée (non mesurée sur H100)

Sur RTX 6000 Ada partagée, 1,9 exemple par seconde par modèle, soit 15 à 20 h par modèle. Les H100 devraient aller 2 à 3 fois plus vite : 6 à 10 h par modèle, donc 2 jobs de 24 h au plus par nœud. À mesurer sur le test.
