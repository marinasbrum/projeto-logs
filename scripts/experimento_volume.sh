#!/usr/bin/env bash
# Experimento principal (seção 5): Q2 em Hadoop e Spark, bases de 10 mil, 1 milhão e
# 10 milhões de registros, 3 execuções por combinação, paralelismo padrão do ambiente.
# Uso: bash scripts/experimento_volume.sh
#      REPETICOES=5 bash scripts/experimento_volume.sh   (mais execuções)
set -uo pipefail
source "$(dirname "$0")/config.sh"
REP="${REPETICOES:-3}"

for base in 10k 1m 10m; do
    for fw in hadoop spark; do
        bash "$PROJ/scripts/medir_q2.sh" "$fw" "$base" padrao "$REP"
    done
done
python3 "$PROJ/scripts/resumir.py"
