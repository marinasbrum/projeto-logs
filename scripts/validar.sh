#!/usr/bin/env bash
# Etapa D: roda todas as consultas sobre logs_exemplo.csv (Hadoop Q1-Q3, Spark Q1-Q5)
# e compara com dados/resultados_esperados.txt.
# Uso: bash scripts/validar.sh              -> roda tudo e compara
#      bash scripts/validar.sh --sem-rodar  -> só compara as saídas que já estão no HDFS
# Relatório: resultados/validacao/validacao.txt
set -euo pipefail
source "$(dirname "$0")/config.sh"

if [ "${1:-}" != "--sem-rodar" ]; then
    bash "$PROJ/scripts/rodar_hadoop.sh" exemplo q1 q2 q3
    bash "$PROJ/scripts/rodar_spark.sh" exemplo q1,q2,q3,q4,q5
fi

DIR="$RESULTADOS/validacao"
rm -rf "$DIR"
mkdir -p "$DIR/hadoop" "$DIR/spark"
for q in q1 q2 q3; do
    hdfs dfs -cat "$HDFS_SAIDA/hadoop/exemplo/$q/part-*" > "$DIR/hadoop/$q.txt"
done
for q in q1 q2 q3 q4 q5; do
    hdfs dfs -cat "$HDFS_SAIDA/spark/exemplo/$q/part-*" > "$DIR/spark/$q.txt"
done

echo
echo "===== VALIDAÇÃO ====="
python3 "$PROJ/scripts/comparar.py" "$PROJ/dados/resultados_esperados.txt" \
    "$DIR/hadoop" "$DIR/spark" | tee "$DIR/validacao.txt"
