#!/usr/bin/env bash
# Roda consultas MapReduce sobre uma base do HDFS e mostra o resultado.
# Uso: bash scripts/rodar_hadoop.sh <exemplo|10k|1m|10m> [q1 q2 q3]
# Saída no HDFS: $HDFS_SAIDA/hadoop/<base>/<consulta>/part-r-00000
set -euo pipefail
source "$(dirname "$0")/config.sh"

BASE="${1:?Informe a base: exemplo, 10k, 1m ou 10m}"
shift
CONSULTAS="${*:-q1 q2 q3}"

[ -f "$JAR_MR" ] || { echo "Falta $JAR_MR. Rode antes: bash hadoop/compilar.sh"; exit 1; }
ENTRADA="$HDFS_DADOS/$(arquivo_base "$BASE")"
read -r -a OPS <<< "$(opcoes_hadoop "")"

for q in $CONSULTAS; do
    CLASSE="$(classe_mr "$q")"
    SAIDA="$HDFS_SAIDA/hadoop/$BASE/$q"
    hdfs dfs -rm -r -f -skipTrash "$SAIDA" >/dev/null 2>&1 || true   # o Hadoop não sobrescreve saída
    echo
    echo ">> hadoop jar hadoop/logs-mr.jar $CLASSE ${OPS[*]+${OPS[*]} }$ENTRADA $SAIDA"
    hadoop jar "$JAR_MR" "$CLASSE" ${OPS[@]+"${OPS[@]}"} "$ENTRADA" "$SAIDA"
    echo "== Resultado $q (até 20 linhas) =="
    hdfs dfs -cat "$SAIDA/part-r-*" 2>/dev/null | head -20 || true
done
