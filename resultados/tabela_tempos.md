### Q2 — tempo por volume de dados (paralelismo padrão do ambiente)

| Framework | Registros | Paralelismo | Execução 1 (s) | Execução 2 (s) | Execução 3 (s) | Mediana (s) |
|---|---|---|---|---|---|---|
| Hadoop | 10 mil | padrao | 39,24 | 34,70 | 32,70 | 34,70 |
| Spark | 10 mil | padrao | 43,62 | 35,50 | 35,81 | 35,81 |
| Hadoop | 1 milhão | padrao | 36,72 | 36,90 | 36,74 | 36,74 |
| Spark | 1 milhão | padrao | 36,00 | 36,20 | 36,44 | 36,20 |
| Hadoop | 10 milhões | padrao | 49,91 | 50,81 | 51,93 | 50,81 |
| Spark | 10 milhões | padrao | 43,02 | 42,00 | 41,89 | 42,00 |
