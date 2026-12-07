#!/usr/bin/env bash
# Liga HDFS, YARN e o Spark no cluster do terminal web da disciplina.
# Rode no master, no início de TODA sessão nova (a imagem não sobe os serviços sozinha).
# Sequência que funcionou no cluster do grupo (imagem gersoncavalheiro/spark-aula:3.5.0, 3 nós).
#
# Uso: bash scripts/ligar_cluster.sh
#      source ~/.bashrc
set -u
RESOLVER="${RESOLVER:-/usr/local/bin/hadoop-resolver-nos}"
NAMENODE_DIR="${NAMENODE_DIR:-/data/hdfs/namenode}"
CONF="${HADOOP_CONF_DIR:-/opt/hadoop/etc/hadoop}"

passo() { echo; echo "== $*"; }

passo "1/6 Configurar os nomes dos nós (master e workers)"
if [ -x "$RESOLVER" ]; then
    sudo "$RESOLVER"
    WORKERS="$(awk 'tolower($1)=="host" { for (i = 2; i <= NF; i++) print $i }' ~/.ssh/config 2>/dev/null \
               | grep -E '^worker' | sort -u)"
    [ -z "$WORKERS" ] && WORKERS="worker-1 worker-2"
    for w in $WORKERS; do
        if ssh -o BatchMode=yes -o ConnectTimeout=5 "$w" true 2>/dev/null; then
            ssh -o BatchMode=yes "$w" "sudo $RESOLVER" && echo "  $w: ok"
        else
            echo "  $w: não respondeu (a sessão foi criada com esse nó?)"
        fi
    done
else
    echo "  $RESOLVER não existe nesta imagem; pulando este passo."
fi

passo "2/6 Formatar o HDFS (só na primeira vez)"
if [ -f "$NAMENODE_DIR/current/VERSION" ]; then
    echo "  já formatado"
else
    hdfs namenode -format -nonInteractive
fi

passo "3/6 Subir HDFS e YARN"
start-dfs.sh
start-yarn.sh

passo "4/6 Esperar o HDFS sair do modo de segurança (até 2 min)"
timeout 120 hdfs dfsadmin -safemode wait || echo "  ainda em safe mode; se continuar: hdfs dfsadmin -safemode leave"

passo "5/6 Spark (PySpark)"
export PATH="$HOME/.local/bin:$PATH"
if command -v spark-submit >/dev/null 2>&1; then
    echo "  spark-submit: $(command -v spark-submit)"
else
    sudo apt-get update -qq && sudo apt-get install -y -qq python3-pip
    pip3 install --user pyspark || pip3 install --user --break-system-packages pyspark
fi

passo "6/6 Variáveis no ~/.bashrc (valem para todo terminal novo)"
if grep -q "# projeto-logs: ambiente" ~/.bashrc 2>/dev/null; then
    echo "  já configurado"
else
    cat >> ~/.bashrc <<FIM
# projeto-logs: ambiente do cluster
export PATH="\$HOME/.local/bin:\$PATH"
export HADOOP_CONF_DIR=$CONF
export YARN_CONF_DIR=$CONF
FIM
    echo "  acrescentado"
fi

echo
echo "== Serviços neste nó (jps):"
jps 2>/dev/null | grep -vi jps
echo
echo "Pronto. Rode agora:  source ~/.bashrc"
echo "Para conferir:       ssh worker-1 jps   e   yarn node -list"
