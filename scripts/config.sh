#!/usr/bin/env bash
# Configuração comum a todos os scripts (eles fazem "source scripts/config.sh").
# Se o seu ambiente for diferente, ajuste aqui ou exporte a variável antes de rodar.

# Pasta raiz do projeto
PROJ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Pastas no HDFS. Se der "Permission denied" ao criar /dados, rode antes:
#   export HDFS_BASE=/user/$(whoami)
HDFS_BASE="${HDFS_BASE:-/dados}"
HDFS_DADOS="$HDFS_BASE/logs"
HDFS_SAIDA="$HDFS_BASE/saida"

# Cluster do terminal web da disciplina: configuração do Hadoop e PySpark instalado por pip
export HADOOP_CONF_DIR="${HADOOP_CONF_DIR:-/opt/hadoop/etc/hadoop}"
export YARN_CONF_DIR="${YARN_CONF_DIR:-$HADOOP_CONF_DIR}"
export PATH="$HOME/.local/bin:$PATH"

# Master do Spark. Padrão: yarn (os executores rodam nos workers).
# Outros valores: export SPARK_MASTER=local[*]  |  spark://host:7077  |  "" (padrão do spark-defaults)
SPARK_MASTER="${SPARK_MASTER-yarn}"

# Opções extras de memória. Cada contêiner do cluster tem só 1,5 GiB, então:
#   Spark:  512 MB por executor e no driver (o mínimo que o Spark aceita é ~450 MB).
#   Hadoop: ApplicationMaster em contêiner de 1024 MB (o padrão é 1536) e JVMs de
#           300 MB para AM, map e reduce, com buffer de ordenação de 50 MB.
#           Sem isso, na base de 10m os workers estouraram a memória e caíram.
#   export SPARK_EXTRA=""  ou  export HADOOP_EXTRA=""   para usar os padrões do ambiente
SPARK_EXTRA="${SPARK_EXTRA---executor-memory 512m --driver-memory 512m}"
HADOOP_MEM="-D yarn.app.mapreduce.am.resource.mb=1024 -D yarn.app.mapreduce.am.command-opts=-Xmx300m"
HADOOP_MEM="$HADOOP_MEM -D mapreduce.map.java.opts=-Xmx300m -D mapreduce.reduce.java.opts=-Xmx300m"
HADOOP_MEM="$HADOOP_MEM -D mapreduce.task.io.sort.mb=50"
HADOOP_EXTRA="${HADOOP_EXTRA-$HADOOP_MEM}"

# Python usado pelo Spark no driver e nos executores
export PYSPARK_PYTHON="${PYSPARK_PYTHON:-python3}"

JAR_MR="$PROJ/hadoop/logs-mr.jar"
CONSULTAS_PY="$PROJ/spark/consultas.py"
RESULTADOS="$PROJ/resultados"
mkdir -p "$RESULTADOS"

# Nome do arquivo de cada base
arquivo_base() {
    case "$1" in
        exemplo) echo "logs_exemplo.csv" ;;
        10k|1m|10m) echo "logs_$1.csv" ;;
        *) echo "Base desconhecida: $1 (use exemplo, 10k, 1m ou 10m)" >&2; exit 1 ;;
    esac
}

# Número de registros de cada base
registros_base() {
    case "$1" in
        exemplo) echo 100 ;; 10k) echo 10000 ;; 1m) echo 1000000 ;; 10m) echo 10000000 ;;
    esac
}

# Classe Java de cada consulta MapReduce
classe_mr() {
    case "$1" in
        q1) echo "Q1Total" ;; q2) echo "Q2PorIP" ;; q3) echo "Q3PorStatus" ;;
        *) echo "Consulta MapReduce desconhecida: $1 (use q1, q2 ou q3)" >&2; exit 1 ;;
    esac
}

# Endereço do HDFS (ex.: hdfs://namenode:9000). O Spark recebe caminhos completos
# (hdfs://...) para ter certeza de que lê do HDFS e não do disco local.
fs_default() {
    if [ -n "${FS_DEFAULT:-}" ]; then echo "$FS_DEFAULT"; return; fi
    local fs
    fs="$(hdfs getconf -confKey fs.defaultFS 2>/dev/null | tail -1)"
    case "$fs" in
        hdfs://*) echo "${fs%/}" ;;
        *) echo "ERRO: fs.defaultFS='$fs' não é hdfs://. Exporte FS_DEFAULT=hdfs://<host>:<porta>" >&2
           exit 1 ;;
    esac
}

# Master efetivo do Spark (para saber como limitar o paralelismo)
master_spark() {
    if [ -n "$SPARK_MASTER" ]; then echo "$SPARK_MASTER"; return; fi
    local conf="${SPARK_CONF_DIR:-${SPARK_HOME:-/inexistente}/conf}/spark-defaults.conf"
    if [ -f "$conf" ]; then
        local m
        m="$(awk '$1=="spark.master"{print $2}' "$conf" | tail -1)"
        if [ -n "$m" ]; then echo "$m"; return; fi
    fi
    echo "local[*]"
}

# Opções do spark-submit (master + paralelismo). $1 = nº de tarefas simultâneas (vazio = padrão)
opcoes_spark() {
    local p="${1:-}" m ops=""
    m="$(master_spark)"
    [ -n "$SPARK_MASTER" ] && ops="--master $SPARK_MASTER"
    if [ -n "$p" ]; then
        case "$m" in
            yarn*)     ops="$ops --num-executors $p --executor-cores 1 --conf spark.dynamicAllocation.enabled=false" ;;
            spark://*) ops="$ops --total-executor-cores $p --executor-cores 1" ;;
            local*)    ops="--master local[$p]" ;;
        esac
    fi
    echo "$ops $SPARK_EXTRA"
}

# Opções do Hadoop para limitar tarefas simultâneas. $1 = paralelismo (vazio = padrão)
opcoes_hadoop() {
    local p="${1:-}" ops="$HADOOP_EXTRA"
    [ -n "$p" ] && ops="$ops -D mapreduce.job.running.map.limit=$p -D mapreduce.job.running.reduce.limit=$p"
    echo "$ops"
}

# Relógio com frações de segundo
agora() {
    local t
    t="$(date +%s.%N)"
    case "$t" in *N*) python3 -c 'import time; print("%.3f" % time.time())' ;; *) echo "$t" ;; esac
}
