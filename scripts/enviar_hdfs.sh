#!/usr/bin/env bash
# Envia as bases para o HDFS (pasta $HDFS_DADOS, padrão /dados/logs).
# Uso: bash scripts/enviar_hdfs.sh                  -> envia exemplo, 10k, 1m e 10m
#      bash scripts/enviar_hdfs.sh exemplo          -> envia só a base de exemplo
set -euo pipefail
source "$(dirname "$0")/config.sh"

BASES="${*:-exemplo 10k 1m 10m}"
echo ">> hdfs dfs -mkdir -p $HDFS_DADOS"
hdfs dfs -mkdir -p "$HDFS_DADOS"
for b in $BASES; do
    f="$PROJ/dados/$(arquivo_base "$b")"
    if [ ! -f "$f" ]; then
        echo "Arquivo $f não existe. Rode antes: bash scripts/gerar_bases.sh"
        exit 1
    fi
    echo ">> hdfs dfs -put -f $(basename "$f") $HDFS_DADOS/"
    hdfs dfs -put -f "$f" "$HDFS_DADOS/"
done
echo ">> hdfs dfs -ls -h $HDFS_DADOS"
hdfs dfs -ls -h "$HDFS_DADOS"
