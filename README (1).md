# Análise distribuída de registros de acesso com Hadoop e Spark

Disciplina: Processamento Paralelo e Distribuído (IPPD) — UFPel
Integrantes: _preencher_

Consultas Q1–Q5 sobre registros sintéticos de acesso a um servidor web, em Hadoop MapReduce (Java) e Apache Spark (PySpark), lendo os dados do HDFS.

| ID | Consulta | Hadoop (Java) | Spark (PySpark) |
|----|----------|---------------|-----------------|
| Q1 | Total de acessos | `Q1Total` | `q1` |
| Q2 | Acessos por IP | `Q2PorIP` | `q2` |
| Q3 | Acessos por status HTTP | `Q3PorStatus` | `q3` |
| Q4 | Bytes por recurso | — (opcional) | `q4` |
| Q5 | Dez recursos mais acessados | — (opcional) | `q5` |

## Estrutura

```
projeto-logs/
├── README.md
├── relatorio.pdf                  relatório (até 4 páginas)
├── dados/
│   ├── gerar_logs.py              gerador fornecido (determinístico)
│   ├── logs_exemplo.csv           base de validação (100 registros)
│   └── resultados_esperados.txt   gabarito da base de exemplo
├── hadoop/
│   ├── src/                       Q1Total, Q2PorIP, Q3PorStatus e SomaReducer (reducer + combiner)
│   ├── compilar.sh                gera hadoop/logs-mr.jar
│   └── logs-mr-java8.jar          jar pré-compilado (Java 8), usado só se não houver javac
├── spark/
│   └── consultas.py               Q1–Q5 com a API de DataFrames
├── scripts/
│   ├── ligar_cluster.sh           liga HDFS, YARN e o Spark e limita a memória do YARN
│   ├── config.sh                  caminhos e opções comuns (HDFS, Spark, memória das JVMs)
│   ├── gerar_bases.sh             gera 10 mil, 1 milhão e 10 milhões de registros
│   ├── enviar_hdfs.sh             envia as bases ao HDFS
│   ├── rodar_hadoop.sh            roda Q1–Q3 em MapReduce
│   ├── rodar_spark.sh             roda Q1–Q5 em Spark
│   ├── validar.sh + comparar.py   Etapa D: confere com o gabarito
│   ├── medir_q2.sh                mede a Q2 e grava em resultados/tempos.csv
│   ├── experimento_volume.sh      Q2 × {10 mil, 1 milhão, 10 milhões} × {Hadoop, Spark} × 3
│   ├── experimento_paralelismo.sh Q2 × {1, 2, 4 tarefas} × {Hadoop, Spark} × 3 (base 10 milhões)
│   ├── resumir.py                 medianas e tabelas (resultados/tabela_tempos.md)
│   ├── graficos.py                gráficos PNG (precisa de matplotlib)
│   └── info_ambiente.sh           registra versões e recursos em resultados/ambiente.txt
└── resultados/                    validação, tempos, tabelas, gráficos, ambiente e logs
```

## Ambiente

Terminal web da disciplina, imagem `gersoncavalheiro/spark-aula:3.5.0`, com **3 nós**: 1 `master` + 2 workers (`worker-1`, `worker-2`), cada um um contêiner (pod). Núcleos, memória e versões de cada nó ficam em `resultados/ambiente.txt` (`bash scripts/info_ambiente.sh`). O Spark é o PySpark instalado por pip e roda no YARN.
Todos os comandos abaixo são executados no nó master, a partir da pasta `projeto-logs/`.

## 0. Preparar o cluster (em toda sessão nova)

A imagem não sobe os serviços sozinha. O script abaixo configura os nomes dos nós, limita a memória que o YARN anuncia em cada worker, formata o HDFS na primeira vez, sobe HDFS e YARN, envia as bibliotecas do Spark ao HDFS e grava as variáveis de ambiente no `~/.bashrc`:

```bash
bash scripts/ligar_cluster.sh
source ~/.bashrc
# equivale a:
sudo /usr/local/bin/hadoop-resolver-nos
for node in worker-1 worker-2; do ssh "$node" 'sudo /usr/local/bin/hadoop-resolver-nos'; done
# 2048 MB por worker (o padrão do Hadoop é 8192 MB, mas cada contêiner só tem 1,5 GiB)
for node in worker-1 worker-2; do
  ssh "$node" "sudo sed -i 's#</configuration>#<property><name>yarn.nodemanager.resource.memory-mb</name><value>2048</value></property></configuration>#' /opt/hadoop/etc/hadoop/yarn-site.xml"
done
[ -f /data/hdfs/namenode/current/VERSION ] || hdfs namenode -format -nonInteractive
start-dfs.sh && start-yarn.sh
# o spark-defaults.conf da imagem lê as bibliotecas de hdfs:///spark/spark-libs.zip
jar c0f /tmp/spark-libs.zip -C /opt/spark/jars/ . && hdfs dfs -mkdir -p /spark && hdfs dfs -put -f /tmp/spark-libs.zip /spark/
export PATH="$HOME/.local/bin:$PATH" HADOOP_CONF_DIR=/opt/hadoop/etc/hadoop YARN_CONF_DIR=/opt/hadoop/etc/hadoop
```

**Por que limitar a memória do YARN:** sem esse ajuste, o YARN anuncia 8 GB e 8 vcores por worker e coloca tarefas demais no mesmo contêiner. Na primeira tentativa, o job da base de 10 milhões derrubou os dois workers (tempos em `resultados/tempos_tentativa1.csv`, ambiente em `resultados/ambiente_tentativa1.txt`). Com 2048 MB, cabem 2 contêineres de 1024 MB por worker.

Para conferir: `jps` no master mostra NameNode e ResourceManager; `ssh worker-1 jps` mostra DataNode e NodeManager; `yarn node -list` lista os nós ativos.

## 1. Gerar os dados

O gerador usa os valores padrão: semente 42 e 500 IPs distintos (nenhum ajuste em `--ips`).

```bash
bash scripts/gerar_bases.sh
# equivale a:
cd dados
python3 gerar_logs.py --registros 10000    --saida logs_10k.csv
python3 gerar_logs.py --registros 1000000  --saida logs_1m.csv
python3 gerar_logs.py --registros 10000000 --saida logs_10m.csv
cd ..
```

A base de exemplo já vem pronta e foi gerada com `python3 gerar_logs.py --registros 100 --saida logs_exemplo.csv --semente 42 --ips 12`.
Os arquivos grandes não fazem parte do pacote; os comandos acima os recriam de forma idêntica.

## 2. Enviar ao HDFS

```bash
bash scripts/enviar_hdfs.sh
# equivale a:
hdfs dfs -mkdir -p /dados/logs
hdfs dfs -put -f dados/logs_exemplo.csv dados/logs_10k.csv dados/logs_1m.csv dados/logs_10m.csv /dados/logs/
hdfs dfs -ls -h /dados/logs
```

## 3. Compilar o MapReduce

```bash
bash hadoop/compilar.sh
# equivale a:
mkdir -p hadoop/build
javac -encoding UTF-8 -cp "$(hadoop classpath)" -d hadoop/build hadoop/src/*.java
jar cf hadoop/logs-mr.jar -C hadoop/build .
```

## 4. Executar

Hadoop (Q1–Q3):

```bash
bash scripts/rodar_hadoop.sh exemplo            # ou 10k, 1m, 10m
# equivale a, para cada consulta:
hadoop jar hadoop/logs-mr.jar Q2PorIP /dados/logs/logs_exemplo.csv /dados/saida/hadoop/exemplo/q2
hdfs dfs -cat /dados/saida/hadoop/exemplo/q2/part-r-*
```

Spark (Q1–Q5):

```bash
bash scripts/rodar_spark.sh exemplo             # ou 10k, 1m, 10m
# equivale a:
spark-submit --master yarn --executor-memory 512m --driver-memory 512m spark/consultas.py \
    hdfs://<namenode>:<porta>/dados/logs/logs_exemplo.csv \
    hdfs://<namenode>:<porta>/dados/saida/spark/exemplo \
    --consultas q1,q2,q3,q4,q5 --mostrar
```

O endereço `hdfs://<namenode>:<porta>` é o valor de `hdfs getconf -confKey fs.defaultFS`. O script o descobre sozinho.

## 5. Validar (Etapa D)

```bash
bash scripts/validar.sh
```

O script roda Q1–Q3 no Hadoop e Q1–Q5 no Spark sobre `logs_exemplo.csv` e compara com `dados/resultados_esperados.txt`.
Q2, Q3 e Q4 são comparadas sem considerar a ordem; Q5 considera a ordem.
O resultado fica em `resultados/validacao/validacao.txt`.

## 6. Experimentos de desempenho

```bash
bash scripts/info_ambiente.sh             # registra a configuração do cluster
bash scripts/experimento_volume.sh        # 18 execuções
bash scripts/experimento_paralelismo.sh   # 18 execuções na base de 10 milhões
python3 scripts/resumir.py                # medianas -> resultados/tabela_tempos.md
python3 scripts/graficos.py               # -> resultados/grafico_*.png
```

**Critério de medição (igual para os dois frameworks):** tempo de parede do comando inteiro (`hadoop jar` ou `spark-submit`). Inclui inicialização do job ou da sessão, leitura do HDFS, processamento e escrita do resultado no HDFS. Não inclui a geração dos dados nem a remoção da saída anterior. Cada combinação roda 3 vezes, e a tabela apresenta a mediana. Os logs de cada execução ficam em `resultados/logs_execucao/`.

**Paralelismo configurado:**

| Framework | Como o limite de P tarefas simultâneas é aplicado |
|-----------|-----------------------------------------------------|
| Hadoop | `-D mapreduce.job.running.map.limit=P -D mapreduce.job.running.reduce.limit=P` |
| Spark (YARN, usado aqui) | `--num-executors P --executor-cores 1 --conf spark.dynamicAllocation.enabled=false` |
| Spark (standalone) | `--total-executor-cores P --executor-cores 1` |
| Spark (local) | `--master local[P]` |

No experimento de volume ("padrao"), o Hadoop não limita as tarefas simultâneas (um map por bloco do HDFS) e o Spark usa o padrão do ambiente: 2 executores de 1 núcleo, com 512 MB. Nos dois experimentos, o YARN tem 2048 MB por worker, e o Hadoop usa o ApplicationMaster em contêiner de 1024 MB e JVMs de 300 MB (`HADOOP_EXTRA`).

Esse é o paralelismo configurado. Os recursos físicos efetivamente disponíveis (núcleos, memória, nós) estão em `resultados/ambiente.txt`. Como os 3 nós são contêineres, o experimento mede paralelismo dentro desse cluster de contêineres, e não escalabilidade entre máquinas físicas.

## Configuração

Variáveis que podem ser exportadas antes de rodar os scripts (padrões em `scripts/config.sh`):

| Variável | Padrão | Quando mudar |
|----------|--------|--------------|
| `HDFS_BASE` | `/dados` | Permissão negada em `/dados`: use `/user/$(whoami)` |
| `SPARK_MASTER` | `yarn` | `local[*]` para rodar só no master; vazio para o padrão do `spark-defaults.conf` |
| `FS_DEFAULT` | `hdfs getconf -confKey fs.defaultFS` | Se o comando não retornar um endereço `hdfs://` |
| `PYSPARK_PYTHON` | `python3` | Se o Python dos executores tiver outro nome |
| `SPARK_EXTRA` | `--executor-memory 512m --driver-memory 512m` | Outras opções do `spark-submit`; vazio usa os padrões do Spark |
| `HADOOP_EXTRA` | AM em 1024 MB, JVMs de 300 MB, `io.sort.mb` 50 | Opções do job MapReduce; vazio usa os padrões do ambiente |
| `YARN_MEM_MB` | `2048` | Memória que cada worker anuncia ao YARN (usada por `ligar_cluster.sh`) |
| `HADOOP_CONF_DIR` | `/opt/hadoop/etc/hadoop` | Onde o Spark encontra a configuração do HDFS e do YARN |

## Decisões de implementação

- **MapReduce:** cada mapper ignora o cabeçalho e linhas malformadas (contador `Logs/LINHAS_IGNORADAS`) e emite `(chave, 1)`. Na Q2 a chave é o IP. O `SomaReducer` serve de combiner e de reducer, porque a soma é associativa e comutativa. A saída usa `,` como separador (`mapreduce.output.textoutputformat.separator`).
- **Spark:** API de DataFrames com esquema explícito, então não há uma passada extra para inferir tipos. `groupBy().agg()` faz agregação parcial por partição, shuffle por chave e agregação final. Na Q5, `orderBy(desc(acessos), asc(recurso)).limit(10)` vira um top-k. As saídas usam `coalesce(1)`, um arquivo por consulta, como o Hadoop com 1 reducer. Quando roda mais de uma consulta, o DataFrame fica em memória (`df.cache()`) e o CSV é lido uma vez só; com uma consulta, como na medição da Q2, não há cache.

## Créditos

A sequência para ligar o cluster (`hadoop-resolver-nos` no master e nos workers, depois `start-dfs.sh` e `start-yarn.sh`) e a ideia do `cache()` no Spark vieram da versão de Wellington Gomes Machado (repositório `blckwell/trabalho-hadoop-spark`).
