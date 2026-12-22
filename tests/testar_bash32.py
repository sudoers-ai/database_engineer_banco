# -*- coding: utf-8 -*-
"""
Reprova, nos scripts que rodam na maquina do aluno, o que o bash 3.2 (o /bin/bash
do macOS) nao entende.

Ferramenta de quem MANTEM o repositorio. Roda sem banco e sem Docker:

    python3 tests/testar_bash32.py

Ficam de fora os scripts que rodam dentro do contêiner (infra/entrypoint.sh e os
cenarios/*/arquivo.sh). Os abrir.sh, desfazer.sh e conferir.sh dos chamados entram:
o scripts/cenario.sh os carrega na maquina do aluno.
"""
import glob
import os
import re
import sys

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ARQUIVOS = ["Makefile", "scripts/*.sh", "cenarios/*/abrir.sh",
            "cenarios/*/desfazer.sh", "cenarios/*/conferir.sh"]
PROIBIDOS = [
    ("mudar maiusculas na expansao (^ ^^ , ,,)", r"\$\{!?\w+(\[[^]]*\])?(\^|,)"),
    ("declare/local -A, -g ou -n", r"\b(declare|local|typeset|readonly)\s+-[a-zA-Z]*[Agn]"),
    ("mapfile, readarray ou coproc", r"\b(mapfile|readarray|coproc)\b"),
    ("transformacao ${var@Q}", r"\$\{\w+(\[[^]]*\])?@[a-zA-Z]\}"),
    (";& ou ;;& no case", r";;?&"),
    ("indice negativo de array", r"\w\[\s*-\d+\s*\]"),
    ("tamanho negativo em ${var:ini:-n}", r"\$\{\w+:[^}:]*:\s*-"),
    ("|& ou &>>", r"\|&|&>>"),
    ("printf %(...)T", r"%\([^)]*\)T"),
    ("\\u ou \\U (escreva os bytes com \\x)", r"\\[uU][0-9a-fA-F]{4}"),
    ("shopt globstar/lastpipe, wait -n ou read -i/-N", r"\b(globstar|lastpipe)\b|\bwait\s+-n\b|\bread\s+-[a-zA-Z]*[iN]\b"),
    ("-v em teste, BASHPID ou EPOCH*", r"\[\[?\s+(!\s+)?-v\s|\bBASHPID\b|\bEPOCH(SECONDS|REALTIME)\b"),
    ("variavel colada a acento ou simbolo (use ${var})", r"\$[A-Za-z_]\w*(?=[^\x00-\x7f])"),
]


def main():
    erros, lidos = [], 0
    for padrao in ARQUIVOS:
        for caminho in sorted(glob.glob(os.path.join(RAIZ, padrao))):
            lidos += 1
            with open(caminho, encoding="utf-8") as fh:
                for n, linha in enumerate(fh, 1):
                    if linha.lstrip().startswith("#"):
                        continue
                    for nome, regra in PROIBIDOS:
                        if re.search(regra, linha, re.ASCII):
                            erros.append("%s:%d: %s" % (os.path.relpath(caminho, RAIZ), n, nome))
    for e in erros:
        print("  ❌ " + e)
    if erros or not lidos:
        print("❌ %d construção(ões) que o bash 3.2 do macOS não entende." % len(erros))
        return 1
    print("✅ bash 3.2: nada de bash 4 ou mais nos %d scripts da máquina do aluno." % lidos)
    return 0


if __name__ == "__main__":
    sys.exit(main())
