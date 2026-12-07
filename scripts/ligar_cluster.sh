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
YARN_MEM_MB="${YARN_MEM_MB:-2048}"

passo() { echo; echo "== $*"; }

passo "1/8 Configurar os nomes dos nós (master e workers)"
WORKERS="$(awk 'tolower($1)=="host" { for (i = 2; i <= NF; i++) print $i }' ~/.ssh/config 2>/dev/null \
           | grep -E '^worker' | sort -u)"
[ -z "$WORKERS" ] && WORKERS="worker-1 worker-2"
if [ -x "$RESOLVER" ]; then
    sudo "$RESOLVER"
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

passo "2/8 Memória dos workers para o YARN ($YARN_MEM_MB MB por nó)"
# Cada contêiner tem só 1,5 GiB (cgroup), mas sem esta configuração o YARN anuncia
# 8 GB por nó (padrão do Hadoop). Aí ele coloca tarefas demais no mesmo worker,
# a memória estoura e o Kubernetes mata o contêiner inteiro (DataNode e NodeManager
# juntos). Isso aconteceu na base de 10m. 2048 MB = 2 contêineres de 1024 MB por worker.
for w in $WORKERS; do
    v="$(ssh -o BatchMode=yes -o ConnectTimeout=5 "$w" \
        "f=$CONF/yarn-site.xml; grep -q yarn.nodemanager.resource.memory-mb \$f || sudo sed -i 's#</configuration>#  <property><name>yarn.nodemanager.resource.memory-mb</name><value>$YARN_MEM_MB</value></property>\n</configuration>#' \$f; grep -o 'memory-mb</name><value>[0-9]*' \$f | grep -o '[0-9]*\$'" 2>/dev/null)"
    if [ -n "$v" ]; then echo "  $w: $v MB"; else echo "  $w: não respondeu"; fi
done

passo "3/8 Formatar o HDFS (só na primeira vez)"
if [ -f "$NAMENODE_DIR/current/VERSION" ]; then
    echo "  já formatado"
else
    hdfs namenode -format -nonInteractive
fi

passo "4/8 Subir HDFS e YARN"
start-dfs.sh
stop-yarn.sh >/dev/null 2>&1   # reinicia o YARN para valer o limite do passo 2
start-yarn.sh

passo "5/8 Esperar o HDFS sair do modo de segurança (até 2 min)"
timeout 120 hdfs dfsadmin -safemode wait || echo "  ainda em safe mode; se continuar: hdfs dfsadmin -safemode leave"

passo "6/8 Spark (PySpark)"
export PATH="$HOME/.local/bin:$PATH"
if command -v spark-submit >/dev/null 2>&1; then
    echo "  spark-submit: $(command -v spark-submit)"
else
    sudo apt-get update -qq && sudo apt-get install -y -qq python3-pip
    pip3 install --user pyspark || pip3 install --user --break-system-packages pyspark
fi

passo "7/8 Bibliotecas do Spark no HDFS (spark.yarn.archive)"
# O Spark da imagem procura as bibliotecas num arquivo do HDFS. Como o HDFS
# começa vazio em toda sessão, o arquivo precisa ser criado e enviado de novo.
SPARK_DIR="${SPARK_HOME:-/opt/spark}"
ARQUIVO="$(awk '$1=="spark.yarn.archive" { print $2 }' "$SPARK_DIR/conf/spark-defaults.conf" 2>/dev/null | tail -1)"
if [ -z "$ARQUIVO" ]; then
    echo "  spark.yarn.archive não configurado; nada a fazer."
elif hdfs fsck "$ARQUIVO" 2>/dev/null | grep -q "is HEALTHY"; then
    echo "  já existe e está íntegro: $ARQUIVO"
else
    echo "  criando $ARQUIVO a partir de $SPARK_DIR/jars (uns 300 MB, leva ~30 s)"
    if command -v jar >/dev/null 2>&1; then
        jar c0f /tmp/spark-libs.zip -C "$SPARK_DIR/jars/" .
    else
        (cd "$SPARK_DIR/jars" && python3 -m zipfile -c /tmp/spark-libs.zip ./*.jar)
    fi
    hdfs dfs -mkdir -p "$(dirname "$ARQUIVO")"
    hdfs dfs -put -f /tmp/spark-libs.zip "$ARQUIVO" && echo "  enviado: $ARQUIVO"
    rm -f /tmp/spark-libs.zip
fi

passo "8/8 Variáveis no ~/.bashrc (valem para todo terminal novo)"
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
echo "Para conferir:       ssh worker-1 jps   e   yarn node -list   (2 nós RUNNING)"
