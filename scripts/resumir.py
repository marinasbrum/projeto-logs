#!/usr/bin/env python3
"""Resume resultados/tempos.csv: execuções e mediana por framework, base e paralelismo.

Uso: python3 scripts/resumir.py [resultados/tempos.csv]

Gera:
  resultados/tabela_tempos.md   tabelas prontas para o relatório (formato da seção 5)
  resultados/medianas.csv       uma linha por combinação, para gráficos
Só entram execuções com status "ok".
"""
import csv
import statistics
import sys
from collections import OrderedDict
from pathlib import Path

PROJ = Path(__file__).resolve().parent.parent
ORDEM_BASE = {"exemplo": 0, "10k": 1, "1m": 2, "10m": 3}
NOME_BASE = {"exemplo": "100", "10k": "10 mil", "1m": "1 milhão", "10m": "10 milhões"}
NOME_FW = {"hadoop": "Hadoop", "spark": "Spark"}


def fmt(x):
    return ("%.2f" % x).replace(".", ",")


def chave_p(p):
    return (0, 0) if p == "padrao" else (1, int(p))


def main():
    caminho = Path(sys.argv[1]) if len(sys.argv) > 1 else PROJ / "resultados" / "tempos.csv"
    if not caminho.exists():
        sys.exit("Arquivo %s não existe. Rode antes os experimentos." % caminho)

    grupos = OrderedDict()
    erros = 0
    with caminho.open(encoding="utf-8") as f:
        for linha in csv.DictReader(f):
            if linha["status"] != "ok":
                erros += 1
                continue
            k = (linha["framework"], linha["base"], linha["paralelismo"])
            grupos.setdefault(k, []).append(float(linha["segundos"]))

    chaves = sorted(grupos, key=lambda k: (chave_p(k[2]), ORDEM_BASE.get(k[1], 9), k[0]))
    n_col = max(len(v) for v in grupos.values()) if grupos else 3

    saida_md = []
    medianas = []

    def tabela(titulo, filtro, coluna_extra=None):
        sel = [k for k in chaves if filtro(k)]
        if not sel:
            return
        cab = ["Framework", "Registros", "Paralelismo"] + ["Execução %d (s)" % (i + 1) for i in range(n_col)]
        cab += ["Mediana (s)"] + ([coluna_extra[0]] if coluna_extra else [])
        saida_md.append("### " + titulo + "\n")
        saida_md.append("| " + " | ".join(cab) + " |")
        saida_md.append("|" + "---|" * len(cab))
        for k in sel:
            tempos = grupos[k]
            med = statistics.median(tempos)
            cel = [NOME_FW.get(k[0], k[0]), NOME_BASE.get(k[1], k[1]), k[2]]
            cel += [fmt(t) for t in tempos] + ["—"] * (n_col - len(tempos))
            cel += [fmt(med)] + ([coluna_extra[1](k, med)] if coluna_extra else [])
            saida_md.append("| " + " | ".join(cel) + " |")
        saida_md.append("")

    for k in chaves:
        t = grupos[k]
        medianas.append({"framework": k[0], "base": k[1], "paralelismo": k[2], "n": len(t),
                         "mediana_s": round(statistics.median(t), 3),
                         "min_s": round(min(t), 3), "max_s": round(max(t), 3)})

    tabela("Q2 — tempo por volume de dados (paralelismo padrão do ambiente)",
           lambda k: k[2] == "padrao")

    def speedup(k, med):
        base1 = grupos.get((k[0], k[1], "1"))
        return fmt(statistics.median(base1) / med) if base1 else "—"

    tabela("Q2 — tempo por paralelismo configurado (speedup = mediana com 1 / mediana com P)",
           lambda k: k[2] != "padrao", ("Speedup", speedup))

    if erros:
        saida_md.append("_Execuções com erro ignoradas: %d (veja resultados/logs_execucao/)._\n" % erros)

    texto = "\n".join(saida_md)
    (PROJ / "resultados" / "tabela_tempos.md").write_text(texto, encoding="utf-8")
    with (PROJ / "resultados" / "medianas.csv").open("w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=["framework", "base", "paralelismo", "n",
                                          "mediana_s", "min_s", "max_s"])
        w.writeheader()
        w.writerows(medianas)
    print(texto)
    print("Salvo em resultados/tabela_tempos.md e resultados/medianas.csv")


if __name__ == "__main__":
    main()
