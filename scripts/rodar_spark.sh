#!/usr/bin/env bash
# Roda as consultas PySpark sobre uma base do HDFS e mostra o resultado.
# Uso: bash scripts/rodar_spark.sh <exemplo|10k|1m|10m> [q1,q2,q3,q4,q5]
# Saída no HDFS: $HDFS_SAIDA/spark/<base>/<consulta>/part-*.csv
set -euo pipefail
source "$(dirname "$0")/config.sh"

BASE="${1:?Informe a base: exemplo, 10k, 1m ou 10m}"
CONSULTAS="${2:-q1,q2,q3,q4,q5}"

FS="$(fs_default)"
ENTRADA="$FS$HDFS_DADOS/$(arquivo_base "$BASE")"
SAIDA="$FS$HDFS_SAIDA/spark/$BASE"
read -r -a OPS <<< "$(opcoes_spark "")"

echo ">> spark-submit ${OPS[*]} spark/consultas.py $ENTRADA $SAIDA --consultas $CONSULTAS --mostrar"
spark-submit ${OPS[@]+"${OPS[@]}"} "$CONSULTAS_PY" "$ENTRADA" "$SAIDA" --consultas "$CONSULTAS" --mostrar
