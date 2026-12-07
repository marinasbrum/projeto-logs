#!/usr/bin/env python3
"""Consultas Q1 a Q5 sobre os registros de acesso, com PySpark (API de DataFrames).

Uso:
  spark-submit spark/consultas.py ENTRADA SAIDA [--consultas q1,q2,q3,q4,q5] [--mostrar]

  ENTRADA  arquivo CSV no HDFS, ex.: hdfs://namenode:9000/dados/logs/logs_exemplo.csv
  SAIDA    pasta no HDFS; cada consulta grava em SAIDA/qN (CSV "chave,valor", sem cabeçalho)
  --mostrar  imprime os resultados na tela (não usar ao medir tempo: roda a consulta de novo)

Compatível com Spark 2.4 e 3.x (Python 3.6 ou mais novo).
"""
import argparse

from pyspark.sql import SparkSession
from pyspark.sql import functions as F
from pyspark.sql.types import IntegerType, LongType, StringType, StructField, StructType

# Esquema explícito: o Spark não precisa ler os dados uma vez a mais só para descobrir os tipos.
ESQUEMA = StructType([
    StructField("timestamp", StringType()),
    StructField("ip", StringType()),
    StructField("recurso", StringType()),
    StructField("status", IntegerType()),
    StructField("bytes", LongType()),
])


def ler_logs(spark, caminho):
    # header=True: a primeira linha é o cabeçalho e não é contada como registro.
    # Cada bloco do arquivo no HDFS vira uma ou mais partições, lidas em paralelo.
    return spark.read.csv(caminho, header=True, schema=ESQUEMA)


def q1_total(df):
    # count() é uma ação: cada partição conta suas linhas e o driver soma os parciais.
    return df.count()


def q2_por_ip(df):
    # groupBy + count: soma parcial em cada partição (como o combiner do Hadoop),
    # shuffle das chaves por IP e soma final.
    return df.groupBy("ip").agg(F.count(F.lit(1)).alias("acessos"))


def q3_por_status(df):
    return df.groupBy("status").agg(F.count(F.lit(1)).alias("acessos"))


def q4_bytes_por_recurso(df):
    return df.groupBy("recurso").agg(F.sum("bytes").alias("bytes"))


def q5_top10_recursos(df):
    # Contagem decrescente; empate desfeito pelo nome do recurso em ordem crescente.
    # orderBy + limit vira um "top-k" (TakeOrderedAndProject): cada partição guarda só os 10 melhores.
    return (df.groupBy("recurso").agg(F.count(F.lit(1)).alias("acessos"))
              .orderBy(F.col("acessos").desc(), F.col("recurso").asc())
              .limit(10))


CONSULTAS = {
    "q2": q2_por_ip,
    "q3": q3_por_status,
    "q4": q4_bytes_por_recurso,
    "q5": q5_top10_recursos,
}


def gravar(df, destino):
    # coalesce(1): um único arquivo de saída (o resultado é pequeno), como o Hadoop com 1 reducer.
    df.coalesce(1).write.mode("overwrite").csv(destino)


def mostrar(nome, df, ordenar):
    print("== %s ==" % nome.upper())
    if ordenar:
        df = df.orderBy(df.columns[0])
    for linha in df.limit(50).collect():
        print("%s,%s" % (linha[0], linha[1]))


def main():
    parser = argparse.ArgumentParser(description="Consultas Q1-Q5 sobre logs de acesso (PySpark)")
    parser.add_argument("entrada", help="CSV de entrada no HDFS")
    parser.add_argument("saida", help="pasta de saída no HDFS")
    parser.add_argument("--consultas", default="q1,q2,q3,q4,q5",
                        help="lista separada por vírgula (padrão: q1,q2,q3,q4,q5)")
    parser.add_argument("--mostrar", action="store_true", help="imprime os resultados na tela")
    args = parser.parse_args()

    consultas = [c.strip().lower() for c in args.consultas.split(",") if c.strip()]
    invalidas = [c for c in consultas if c != "q1" and c not in CONSULTAS]
    if invalidas:
        parser.error("consulta(s) desconhecida(s): %s" % ", ".join(invalidas))

    spark = SparkSession.builder.appName("Logs - " + ",".join(consultas)).getOrCreate()
    spark.sparkContext.setLogLevel("WARN")

    df = ler_logs(spark, args.entrada)
    saida = args.saida.rstrip("/")

    # Com mais de uma consulta, o DataFrame fica em memória depois da primeira leitura
    # e as seguintes não leem o CSV de novo (ideia do código do colega de grupo).
    # Com uma consulta só, como na medição da Q2, nada muda.
    usar_cache = len(consultas) > 1
    if usar_cache:
        df.cache()

    for q in consultas:
        destino = "%s/%s" % (saida, q)
        if q == "q1":
            total = q1_total(df)
            gravar(spark.createDataFrame([(total,)], ["total"]), destino)
            if args.mostrar:
                print("== Q1 ==\n%d" % total)
        else:
            resultado = CONSULTAS[q](df)
            gravar(resultado, destino)
            if args.mostrar:
                mostrar(q, resultado, ordenar=(q != "q5"))
        print("%s gravada em %s" % (q.upper(), destino))

    if usar_cache:
        df.unpersist()
    spark.stop()


if __name__ == "__main__":
    main()
