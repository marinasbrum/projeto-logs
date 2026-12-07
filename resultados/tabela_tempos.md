### Q2 — tempo por volume de dados (paralelismo padrão do ambiente)

| Framework | Registros | Paralelismo | Execução 1 (s) | Execução 2 (s) | Execução 3 (s) | Mediana (s) |
|---|---|---|---|---|---|---|
| Hadoop | 10 mil | padrao | 39,24 | 34,70 | 32,70 | 34,70 |
| Spark | 10 mil | padrao | 43,62 | 35,50 | 35,81 | 35,81 |
| Hadoop | 1 milhão | padrao | 36,72 | 36,90 | 36,74 | 36,74 |
| Spark | 1 milhão | padrao | 36,00 | 36,20 | 36,44 | 36,20 |
| Hadoop | 10 milhões | padrao | 49,91 | 50,81 | 51,93 | 50,81 |
| Spark | 10 milhões | padrao | 43,02 | 42,00 | 41,89 | 42,00 |

### Q2 — tempo por paralelismo configurado (speedup = mediana com 1 / mediana com P)

| Framework | Registros | Paralelismo | Execução 1 (s) | Execução 2 (s) | Execução 3 (s) | Mediana (s) | Speedup |
|---|---|---|---|---|---|---|---|
| Hadoop | 10 milhões | 1 | 76,96 | 80,72 | 82,87 | 80,72 | 1,00 |
| Spark | 10 milhões | 1 | 47,54 | 48,71 | 47,77 | 47,77 | 1,00 |
| Hadoop | 10 milhões | 2 | 60,74 | 55,38 | 60,87 | 60,74 | 1,33 |
| Spark | 10 milhões | 2 | 42,38 | 41,99 | 41,94 | 41,99 | 1,14 |
| Hadoop | 10 milhões | 4 | 50,86 | 50,51 | 50,83 | 50,83 | 1,59 |
| Spark | 10 milhões | 4 | 62,68 | 62,53 | 62,10 | 62,53 | 0,76 |
