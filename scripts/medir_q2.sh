#!/usr/bin/env bash
# Mede o tempo de execução da Q2 e grava cada execução em resultados/tempos.csv.
#
# O tempo medido é o tempo de parede do comando inteiro (hadoop jar / spark-submit):
#   INCLUI  inicialização do job ou da sessão Spark, leitura do HDFS,
#           processamento e escrita do resultado no HDFS.
#   NÃO INCLUI  geração dos dados e remoção da saída anterior.
# O critério é o mesmo para os dois frameworks.
#
# Uso: bash scripts/medir_q2.sh <hadoop|spark> <10k|1m|10m> [paralelismo] [repeticoes]
#   paralelismo: "padrao" (configuração do ambiente) ou 1, 2, 4... (tarefas simultâneas)
#   repeticoes:  padrão 3
# Ex.: bash scripts/medir_q2.sh spark 1m           -> 3 execuções, paralelismo padrão
#      bash scripts/medir_q2.sh hadoop 10m 2 3     -> 3 execuções com 2 tarefas simultâneas
set -uo pipefail
source "$(dirname "$0")/config.sh"

FW="${1:?Informe o framework: hadoop ou spark}"
BASE="${2:?Informe a base: 10k, 1m ou 10m}"
P="${3:-padrao}"
N="${4:-3}"
case "$FW" in hadoop|spark) ;; *) echo "Framework inválido: $FW"; exit 1 ;; esac
ARQ="$(arquivo_base "$BASE")" || exit 1
PP=""; [ "$P" != "padrao" ] && PP="$P"

CSV="$RESULTADOS/tempos.csv"
[ -f "$CSV" ] || echo "data_hora,framework,consulta,base,registros,paralelismo,execucao,segundos,status" > "$CSV"
LOGS="$RESULTADOS/logs_execucao"
mkdir -p "$LOGS"

ENTRADA="$HDFS_DADOS/$ARQ"
SAIDA="$HDFS_SAIDA/medicao/${FW}_${BASE}_p${P}"
if [ "$FW" = hadoop ]; then
    [ -f "$JAR_MR" ] || { echo "Falta $JAR_MR. Rode antes: bash hadoop/compilar.sh"; exit 1; }
    read -r -a OPS <<< "$(opcoes_hadoop "$PP")"
    CMD=(hadoop jar "$JAR_MR" Q2PorIP ${OPS[@]+"${OPS[@]}"} "$ENTRADA" "$SAIDA")
else
    FS="$(fs_default)" || exit 1
    read -r -a OPS <<< "$(opcoes_spark "$PP")"
    CMD=(spark-submit ${OPS[@]+"${OPS[@]}"} "$CONSULTAS_PY" "$FS$ENTRADA" "$FS$SAIDA" --consultas q2)
fi
echo ">> ${CMD[*]}"

# Execuções anteriores desta mesma combinação continuam a numeração
ANTERIORES="$(awk -F, -v f="$FW" -v b="$BASE" -v p="$P" '$2==f && $4==b && $6==p' "$CSV" | wc -l)"

for i in $(seq 1 "$N"); do
    EXEC=$((ANTERIORES + i))
    hdfs dfs -rm -r -f -skipTrash "$SAIDA" >/dev/null 2>&1   # fora da medição
    LOG="$LOGS/${FW}_${BASE}_p${P}_exec${EXEC}.log"
    INICIO="$(agora)"
    "${CMD[@]}" > "$LOG" 2>&1
    RC=$?
    FIM="$(agora)"
    SEG="$(awk -v a="$INICIO" -v b="$FIM" 'BEGIN { printf "%.2f", b - a }')"
    ST="ok"; [ "$RC" -ne 0 ] && ST="erro_$RC"
    echo "$(date '+%Y-%m-%d %H:%M:%S'),$FW,q2,$BASE,$(registros_base "$BASE"),$P,$EXEC,$SEG,$ST" >> "$CSV"
    echo "$FW | base $BASE | paralelismo $P | execução $EXEC: ${SEG} s [$ST]  (log: ${LOG#$PROJ/})"
    [ "$ST" = ok ] || echo "   -> deu erro; veja o log acima (tail -50 ${LOG#$PROJ/})"
done
