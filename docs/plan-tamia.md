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

## Mise à jour du 5 décembre 2026 : liste complète des 90 derniers jours

`all_llms.py` contient maintenant `recent_general` (47 modèles) et `recent_specialized` (19 modèles), en plus de `specialized` (13). Total : 79 modèles à passer sur TamIA, par lots de 4 (un par GPU), soit 20 nœuds. Exclus : variantes de traduction, d'agent et monolingues ja/ar/ru/wo.

Ordre de passage (priorité : spécialisés demandés, puis familles généralistes, puis spécialisés récents). Ce regroupement remplace celui du tableau initial (qui reste valable pour les affectations GPU des lots spécialisés si on préfère les séparer par domaine).

| Lot | GPU 0 | GPU 1 | GPU 2 | GPU 3 |
|---|---|---|---|---|
| 1 | Qwen4-35B-A3B-FP8 | prelude-base | BioMistral-7B | Fin-R1 |
| 2 | FinanceGemma-E4B | Saul-7B-Instruct-v1 | Romulus-cpt-Llama-3.1-8B-v0.1-Instruct | Open-Insurance-LLM-Llama3-8B |
| 3 | Reinsure-8B | medgemma-2-26B-A4B-it | medgemma-2-E4B-it | medgemma-27b-text-it |
| 4 | Fin-o1-8B | Inkling-2-Mini | Olala-v1.0-mini-7A1B | Olala-v1.0-mini-7A1B-base |
| 5 | Olala-v1.0-mini-7A1B-SFT | Luciole-23B-Thinking-1.1 | Luciole-8B-KD-Math-Thinking-1.1 | Luciole-8B-KD-Math-Base |
| 6 | Bielik-One-11B-v3.1-r1 | Bielik-One-4B-r1 | Aion-1.0-Instruct-2.3B | NVIDIA-Nemotron-3.5-Bolt-E4B-BF16 |
| 7 | NVIDIA-Nemotron-3.5-Bolt-E2B-BF16 | Nemotron-Labs-Sigma-8B | Nemotron-Labs-Sigma-8B-instruct | Nemotron-Labs-Sigma-3B |
| 8 | Nemotron-Labs-Sigma-3B-instruct | NVIDIA-Nemotron-Labs-Dory1.0-4B-BF16 | Raon-1-mini | Raon-1-nano |
| 9 | MiniCPM5-15B-A2.5B | MiniCPM5-2B | olmicro-2.7b-base | olmicro-1.4b-base |
| 10 | olmicro-810m-base | olmicro-450m-base | olmicro-275m-base | LFM3-1.7B |
| 11 | LFM3-1.7B-Base | LFM2.5-24B-A2B | LFM2.5-24B-A2B-Base | Nanbeige4.3-33B |
| 12 | Nanbeige4.3-33B-Base | granite-switch-4.1-8b | granite-4.1-8b-llmon-preview | granite-4.1-3b-llmon-preview |
| 13 | Xing4.0-29B-A4B | Nex-N2.5-mini | MemT-1.0-Nano | Hy-Memory-30B-A3B |
| 14 | Nemotron-SEA-LION-v4.8-30B-A3B | Nemotron-SEA-LION-v5-E4B | Prelude-SFT-Propella-Excellent-v0.2 | prelude-long |
| 15 | Bielik-11B-v3.2-Instruct | Bielik-11B-v3.1-Instruct | Apertus-v1.5-8B-base | salamandra-7b-fc-2610-evo |
| 16 | Sentiment-Analysis-7B | cellgemma-e4b | Carbon-X | Carbon-X-Base |
| 17 | Carbon-X-SFT | Sage-A1.5 | MedErtas-v0.1-31B-LS | MedErtas-v0.1-27B-LS |
| 18 | AxonMed-32B-Flash | AxonMed-32B-Thinking | AxonMed-7B-Flash | AxonMed-7B-Thinking |
| 19 | HuatuoGPT-3-9B | Sage-Med-Preview | Inkling2-Mini-MedicalTrialReasoning-v1 | Qwen3-1.7B-WSP-Clinical |
| 20 | Uraion-Cyber-Preview | Vex-35B-A3B-CyberAgent | Styx-12B-CyberAgent |  |

Contraintes : supprimer les poids de chaque lot après son job (quota 500 Gio), vérifier `sshare` entre les lots, et traiter à part les modèles à architecture personnalisée (Olala, Raon, Aion, Dory, Sigma, Inkling2, LFM3, Granite Switch) : ils peuvent exiger `trust_remote_code` ou un transformers plus récent. Un modèle qui ne charge pas est noté et sauté, sans bloquer le lot.
