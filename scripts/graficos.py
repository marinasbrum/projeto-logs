#!/usr/bin/env python3
"""Gera os gráficos do relatório a partir de resultados/tempos.csv.

Uso: python3 scripts/graficos.py [resultados/tempos.csv]
Precisa de matplotlib (pip install matplotlib). Se o cluster não tiver, copie
resultados/tempos.csv para o seu computador (ou Google Colab) e rode lá.

Gera:
  resultados/grafico_volume.png       mediana do tempo da Q2 x nº de registros
  resultados/grafico_paralelismo.png  mediana do tempo e speedup x paralelismo
O ponto é a mediana; a barra vertical vai do menor ao maior tempo medido.
"""
import csv
import statistics
import sys
from pathlib import Path

try:
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
except ImportError:
    sys.exit("matplotlib não instalado. Rode: pip install matplotlib  (ou gere no seu computador/Colab)")

PROJ = Path(__file__).resolve().parent.parent
CORES = {"hadoop": "#257de0", "spark": "#f47230"}          # azul e laranja (seguros para daltonismo)
NOMES = {"hadoop": "Hadoop MapReduce", "spark": "Spark"}
TINTA, TINTA_2, GRADE, EIXO = "#191919", "#666666", "#e7e7e7", "#c2c2c2"
REGISTROS = {"exemplo": 100, "10k": 10_000, "1m": 1_000_000, "10m": 10_000_000}
ROTULO_BASE = {10_000: "10 mil", 1_000_000: "1 milhão", 10_000_000: "10 milhões", 100: "100"}


def carregar(caminho):
    grupos = {}
    with open(caminho, encoding="utf-8") as f:
        for l in csv.DictReader(f):
            if l["status"] == "ok":
                grupos.setdefault((l["framework"], l["base"], l["paralelismo"]), []).append(float(l["segundos"]))
    return grupos


def estilo(ax, titulo, xlabel, ylabel):
    ax.set_title(titulo, loc="left", fontsize=12, color=TINTA, pad=12)
    ax.set_xlabel(xlabel, color=TINTA_2)
    ax.set_ylabel(ylabel, color=TINTA_2)
    ax.grid(axis="y", color=GRADE, linewidth=0.8)
    ax.set_axisbelow(True)
    for lado in ("top", "right", "left"):
        ax.spines[lado].set_visible(False)
    ax.spines["bottom"].set_color(EIXO)
    ax.tick_params(colors=TINTA_2, length=0)


def serie(ax, xs, grupos_fw, fw):
    med = [statistics.median(t) for t in grupos_fw]
    baixo = [m - min(t) for m, t in zip(med, grupos_fw)]
    alto = [max(t) - m for m, t in zip(med, grupos_fw)]
    ax.errorbar(xs, med, yerr=[baixo, alto], color=CORES[fw], linewidth=2, marker="o",
                markersize=7, markeredgecolor="white", markeredgewidth=1.5,
                capsize=4, elinewidth=1.2, label=NOMES[fw])
    return med


def rotular_fim(ax, itens):
    """Rótulo direto no fim de cada linha; afasta rótulos que ficariam sobrepostos."""
    if not itens:
        return
    y0, y1 = ax.get_ylim()
    folga = 0.06 * (y1 - y0)
    itens = sorted(itens, key=lambda i: i[1])
    ys = [i[1] for i in itens]
    for k in range(1, len(ys)):
        if ys[k] - ys[k - 1] < folga:
            ys[k] = ys[k - 1] + folga
    for (x, _, texto), y in zip(itens, ys):
        ax.annotate(texto, (x, y), xytext=(10, 0), textcoords="offset points",
                    va="center", color=TINTA, fontsize=9, annotation_clip=False)


def grafico_volume(grupos, destino):
    fig, ax = plt.subplots(figsize=(7, 4.2), dpi=150)
    tem = False
    fins = []
    for fw in ("hadoop", "spark"):
        bases = sorted({b for (f, b, p) in grupos if f == fw and p == "padrao"}, key=lambda b: REGISTROS[b])
        if not bases:
            continue
        tem = True
        xs = [REGISTROS[b] for b in bases]
        med = serie(ax, xs, [grupos[(fw, b, "padrao")] for b in bases], fw)
        fins.append((xs[-1], med[-1], NOMES[fw]))
        ax.set_xticks(xs)
        ax.set_xticklabels([ROTULO_BASE[x] for x in xs])
    if not tem:
        plt.close(fig)
        return False
    ax.set_xscale("log")
    ax.set_xticks(sorted({x for x in REGISTROS.values() if x >= 10_000}))
    ax.set_xticklabels(["10 mil", "1 milhão", "10 milhões"])
    ax.minorticks_off()
    ax.set_ylim(bottom=0)
    rotular_fim(ax, fins)
    estilo(ax, "Q2 (acessos por IP): mediana do tempo por volume de dados",
           "Registros (escala logarítmica)", "Tempo (s)")
    ax.legend(frameon=False, loc="upper left")
    fig.tight_layout()
    fig.savefig(destino)
    plt.close(fig)
    return True


def grafico_paralelismo(grupos, destino):
    combos = [(f, b, p) for (f, b, p) in grupos if p != "padrao"]
    if not combos:
        return False
    base = max({b for (_, b, _) in combos}, key=lambda b: REGISTROS[b])
    fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(11, 4.2), dpi=150)
    niveis_todos = set()
    fins1, fins2 = [], []
    for fw in ("hadoop", "spark"):
        niveis = sorted({int(p) for (f, b, p) in combos if f == fw and b == base})
        if not niveis:
            continue
        niveis_todos.update(niveis)
        med = serie(ax1, niveis, [grupos[(fw, base, str(p))] for p in niveis], fw)
        fins1.append((niveis[-1], med[-1], NOMES[fw]))
        if 1 in niveis:
            sp = [med[0] / m for m in med]
            ax2.plot(niveis, sp, color=CORES[fw], linewidth=2, marker="o", markersize=7,
                     markeredgecolor="white", markeredgewidth=1.5, label=NOMES[fw])
            fins2.append((niveis[-1], sp[-1], NOMES[fw]))
    niveis = sorted(niveis_todos)
    ax2.plot(niveis, [n / niveis[0] for n in niveis], color=TINTA_2, linestyle="--", linewidth=1,
             label="Ideal (linear)")
    for ax in (ax1, ax2):
        ax.set_xticks(niveis)
        ax.set_ylim(bottom=0)
    rotular_fim(ax1, fins1)
    rotular_fim(ax2, fins2)
    estilo(ax1, "Mediana do tempo (base %s)" % ROTULO_BASE[REGISTROS[base]],
           "Tarefas simultâneas configuradas", "Tempo (s)")
    estilo(ax2, "Speedup em relação a 1 tarefa", "Tarefas simultâneas configuradas", "Speedup (×)")
    ax1.legend(frameon=False, loc="upper right")
    ax2.legend(frameon=False, loc="upper left")
    fig.tight_layout()
    fig.savefig(destino)
    plt.close(fig)
    return True


def main():
    caminho = Path(sys.argv[1]) if len(sys.argv) > 1 else PROJ / "resultados" / "tempos.csv"
    if not caminho.exists():
        sys.exit("Arquivo %s não existe. Rode antes os experimentos." % caminho)
    grupos = carregar(caminho)
    destino = caminho.parent
    if grafico_volume(grupos, destino / "grafico_volume.png"):
        print("Gerado:", destino / "grafico_volume.png")
    if grafico_paralelismo(grupos, destino / "grafico_paralelismo.png"):
        print("Gerado:", destino / "grafico_paralelismo.png")


if __name__ == "__main__":
    main()
