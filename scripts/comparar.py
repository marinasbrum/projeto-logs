#!/usr/bin/env python3
"""Compara as saídas das consultas com dados/resultados_esperados.txt.

Uso: python3 scripts/comparar.py dados/resultados_esperados.txt PASTA [PASTA ...]

Cada PASTA (ex.: resultados/validacao/hadoop) deve ter q1.txt ... q5.txt com as
linhas "chave,valor" (ou "chave<TAB>valor"). Arquivos ausentes são pulados.
Q2, Q3 e Q4 são comparadas sem considerar a ordem; Q5 considera a ordem.
Sai com código 1 se alguma consulta divergir.
"""
import re
import sys
from pathlib import Path

ORDEM_IMPORTA = {"q5"}


def ler_gabarito(caminho):
    secoes, atual = {}, None
    for linha in Path(caminho).read_text(encoding="utf-8").splitlines():
        m = re.match(r"##\s*(Q\d)", linha)
        if m:
            atual = m.group(1).lower()
            secoes[atual] = []
        elif atual and linha.strip() and not linha.startswith("#"):
            secoes[atual].append(linha.strip())
    return secoes


def separar(linha):
    linha = linha.strip()
    if "\t" in linha:
        chave, valor = linha.rsplit("\t", 1)
    elif "," in linha:
        chave, valor = linha.rsplit(",", 1)
    else:
        chave, valor = "", linha
    return chave.strip(), int(valor.strip())


def normalizar(consulta, linhas):
    pares = [separar(l) for l in linhas if l.strip()]
    if consulta == "q1":                      # "100", "total,100" ou "total\t100"
        return pares[0][1] if len(pares) == 1 else pares
    if consulta in ORDEM_IMPORTA:
        return pares
    return dict(pares)


def diferencas(esperado, obtido):
    if isinstance(esperado, dict) and isinstance(obtido, dict):
        msgs = []
        for k in sorted(set(esperado) | set(obtido)):
            if esperado.get(k) != obtido.get(k):
                msgs.append("   %s: esperado=%s obtido=%s" % (k, esperado.get(k), obtido.get(k)))
        return msgs
    return ["   esperado: %s" % (esperado,), "   obtido:   %s" % (obtido,)]


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        sys.exit(2)
    gabarito = ler_gabarito(sys.argv[1])
    falhou = False
    for pasta in sys.argv[2:]:
        print("### %s" % pasta)
        for q in ["q1", "q2", "q3", "q4", "q5"]:
            arq = Path(pasta) / ("%s.txt" % q)
            if not arq.exists():
                continue
            obtido = normalizar(q, arq.read_text(encoding="utf-8").splitlines())
            esperado = normalizar(q, gabarito[q])
            if obtido == esperado:
                print("%s: OK" % q.upper())
            else:
                falhou = True
                print("%s: DIVERGE" % q.upper())
                print("\n".join(diferencas(esperado, obtido)))
    print("\nRESULTADO: " + ("há divergências" if falhou else "todas as consultas conferem com o gabarito"))
    sys.exit(1 if falhou else 0)


if __name__ == "__main__":
    main()
