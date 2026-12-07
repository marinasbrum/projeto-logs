#!/usr/bin/env bash
# Compila Q1, Q2 e Q3 (MapReduce) e gera hadoop/logs-mr.jar.
# Uso: bash hadoop/compilar.sh
#
# Usa as bibliotecas do próprio Hadoop instalado (hadoop classpath),
# então não é preciso baixar nenhum jar.
# Se o cluster não tiver javac (só JRE), copia o jar pré-compilado para Java 8.
set -euo pipefail
cd "$(dirname "$0")"

if command -v javac >/dev/null 2>&1 && command -v jar >/dev/null 2>&1; then
    rm -rf build && mkdir build
    echo ">> javac -cp \$(hadoop classpath) -d build src/*.java"
    javac -encoding UTF-8 -proc:none -cp "$(hadoop classpath)" -d build src/*.java
    jar cf logs-mr.jar -C build .
    echo "OK: hadoop/logs-mr.jar gerado ($(javac -version 2>&1 | tail -1))."
else
    cp logs-mr-java8.jar logs-mr.jar
    echo "AVISO: javac não encontrado; usando o jar pré-compilado (Java 8): hadoop/logs-mr.jar"
fi
jar tf logs-mr.jar 2>/dev/null | grep -E '^Q[0-9].*\.class$|SomaReducer' || true
