#!/usr/bin/env bash
# Gera as bases experimentais em dados/ com os valores padrão do gerador
# (semente 42, 500 IPs distintos).
# Uso: bash scripts/gerar_bases.sh            -> gera 10k, 1m e 10m
#      bash scripts/gerar_bases.sh 10k 1m     -> gera só as bases indicadas
set -euo pipefail
source "$(dirname "$0")/config.sh"
cd "$PROJ/dados"

BASES="${*:-10k 1m 10m}"
for b in $BASES; do
    n="$(registros_base "$b")"
    [ -n "$n" ] || { echo "Base desconhecida: $b (use 10k, 1m ou 10m)"; exit 1; }
    echo ">> python3 gerar_logs.py --registros $n --saida logs_$b.csv"
    python3 gerar_logs.py --registros "$n" --saida "logs_$b.csv"
done
ls -lh logs_*.csv
