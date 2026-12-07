#!/usr/bin/env bash
# Experimento adicional (seção 5): Q2 com 1, 2 e 4 tarefas simultâneas, na base de 10 milhões.
#   Hadoop: mapreduce.job.running.map.limit / running.reduce.limit = P
#   Spark:  P executores de 1 núcleo (YARN/standalone) ou local[P]
# Isso é PARALELISMO CONFIGURADO. Os recursos físicos reais estão em resultados/ambiente.txt.
# Uso: bash scripts/experimento_paralelismo.sh [base]      (padrão: 10m)
#      NIVEIS="1 2 4 8" bash scripts/experimento_paralelismo.sh
set -uo pipefail
source "$(dirname "$0")/config.sh"
BASE="${1:-10m}"
REP="${REPETICOES:-3}"
NIVEIS="${NIVEIS:-1 2 4}"

for p in $NIVEIS; do
    for fw in hadoop spark; do
        bash "$PROJ/scripts/medir_q2.sh" "$fw" "$BASE" "$p" "$REP"
    done
done
python3 "$PROJ/scripts/resumir.py"
