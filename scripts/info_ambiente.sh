#!/usr/bin/env bash
# Registra a configuração do ambiente em resultados/ambiente.txt (vai para o relatório).
# Uso: bash scripts/info_ambiente.sh
source "$(dirname "$0")/config.sh"
OUT="$RESULTADOS/ambiente.txt"

secao() { echo; echo "## $1"; }
{
    echo "# Ambiente de execução — $(date '+%Y-%m-%d %H:%M')"

    secao "Recursos físicos do master (nó onde os comandos rodam)"
    echo "hostname: $(hostname)"
    echo "nproc (núcleos visíveis): $(nproc 2>/dev/null)"
    grep -m1 'model name' /proc/cpuinfo 2>/dev/null
    free -h 2>/dev/null
    echo -n "limite de CPU do container (cgroup): "
    cat /sys/fs/cgroup/cpu.max 2>/dev/null || cat /sys/fs/cgroup/cpu/cpu.cfs_quota_us 2>/dev/null || echo "não encontrado"
    echo -n "limite de memória do container (cgroup): "
    cat /sys/fs/cgroup/memory.max 2>/dev/null || cat /sys/fs/cgroup/memory/memory.limit_in_bytes 2>/dev/null || echo "não encontrado"

    secao "Topologia: nós do cluster"
    echo "Hosts em /etc/hosts:"
    grep -vE '^\s*(#|$)|localhost|ip6-' /etc/hosts 2>/dev/null | sed 's/^/  /'
    echo "Apelidos SSH (~/.ssh/config):"
    awk 'tolower($1)=="host" { $1 = ""; print " " $0 }' ~/.ssh/config 2>/dev/null
    # Workers: apelidos do ~/.ssh/config (o terminal web cria worker-1, worker-2...);
    # se não houver, nomes worker-N do /etc/hosts; se não, os hosts que o YARN lista
    NOS="$(awk 'tolower($1)=="host" { for (i = 2; i <= NF; i++) print $i }' ~/.ssh/config 2>/dev/null \
           | grep -E '^worker' | sort -u)"
    [ -z "$NOS" ] && NOS="$(grep -oE 'worker-[0-9]+' /etc/hosts 2>/dev/null | sort -u)"
    [ -z "$NOS" ] && NOS="$(yarn node -list 2>/dev/null | awk '/RUNNING/ { split($1, a, ":"); print a[1] }' \
                            | grep -vx "$(hostname)" | sort -u)"
    echo "Workers detectados: $(echo $NOS)"

    secao "Recursos físicos de cada worker (via ssh)"
    for no in $NOS; do
        echo "-- $no"
        ssh -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=no "$no" '
            echo "  hostname: $(hostname)"
            echo "  nproc (núcleos visíveis): $(nproc)"
            free -h | head -2 | sed "s/^/  /"
            echo "  cgroup cpu.max: $(cat /sys/fs/cgroup/cpu.max 2>/dev/null || echo -)"
            echo "  cgroup memory.max: $(cat /sys/fs/cgroup/memory.max 2>/dev/null || echo -)"
        ' 2>/dev/null || echo "  (não foi possível acessar por ssh)"
    done

    secao "Capacidade anunciada pelo YARN em cada nó (recurso configurado)"
    for id in $(yarn node -list 2>/dev/null | awk '/RUNNING/ { print $1 }'); do
        yarn node -status "$id" 2>/dev/null | grep -E 'Node-Id|Memory-Capacity|CPU-Capacity' | sed 's/^\s*/  /'
    done

    secao "Versões"
    java -version 2>&1 | head -2
    hadoop version 2>/dev/null | head -1
    spark-submit --version 2>&1 | grep -iE 'version [0-9]|Using Scala' | head -2
    python3 --version 2>&1

    secao "HDFS"
    echo "fs.defaultFS: $(hdfs getconf -confKey fs.defaultFS 2>/dev/null)"
    echo "dfs.blocksize: $(hdfs getconf -confKey dfs.blocksize 2>/dev/null)"
    echo "dfs.replication: $(hdfs getconf -confKey dfs.replication 2>/dev/null)"
    hdfs dfsadmin -report 2>/dev/null | grep -E 'Live datanodes|^Name:|^Hostname:|Configured Capacity' | head -20

    secao "YARN (NodeManagers = nós que executam tarefas)"
    yarn node -list -all 2>/dev/null | head -20
    CONF_DIR="${HADOOP_CONF_DIR:-${HADOOP_HOME:-/inexistente}/etc/hadoop}"
    for f in yarn-site.xml mapred-site.xml; do
        if [ -f "$CONF_DIR/$f" ]; then
            echo "-- $f (vcores, memória, framework):"
            grep -A1 -E 'cpu-vcores|resource.memory-mb|maximum-allocation|mapreduce.framework.name|map.memory|reduce.memory' \
                "$CONF_DIR/$f" | grep -oE '<(name|value)>[^<]*' | sed 's/<name>/  /; s/<value>/    = /'
        fi
    done

    secao "Spark"
    echo "master efetivo: $(master_spark)"
    SPARK_CONF="${SPARK_CONF_DIR:-${SPARK_HOME:-/inexistente}/conf}/spark-defaults.conf"
    [ -f "$SPARK_CONF" ] && grep -vE '^\s*(#|$)' "$SPARK_CONF"
} > "$OUT" 2>&1

cat "$OUT"
echo
echo "Salvo em ${OUT#$PROJ/}"
