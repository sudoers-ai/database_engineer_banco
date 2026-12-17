# -*- coding: utf-8 -*-
"""
Confere se a documentacao esta coerente com o repositorio.

Ferramenta de quem MANTEM o repositorio. Roda sem banco e sem Docker:

    python3 tests/conferir_docs.py

O que e conferido:
  1. todo link relativo e toda imagem citada nos .md existe no repositorio
     (e toda ancora #secao aponta para um titulo que existe);
  2. todo `make <alvo>` citado nos .md existe no Makefile;
  3. todo `make conferir l=N` (ou e=N) citado tem um caso no scripts/conferir.sh;
  4. todo lab (labs/N_*) esta no tests/seguir_trilha.py;
  5. o `make conferir` aceita e=N (o que a Jornada manda) e l=N, e termina
     com a linha do resultado (e ela que a Jornada mostra ao aluno). Roda
     com um docker falso: nada sobe.
"""
import os
import re
import subprocess
import sys
import tempfile
import unicodedata
from urllib.parse import unquote

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
V, R, F = "\033[92m", "\033[91m", "\033[0m"
erros = []


def ler(caminho):
    with open(os.path.join(RAIZ, caminho), encoding="utf-8") as fh:
        return fh.read()


def arquivos_md():
    for pasta, subpastas, arquivos in os.walk(RAIZ):
        subpastas[:] = [s for s in subpastas if not s.startswith(".") and s != "entregas"]
        for a in arquivos:
            if a.endswith(".md"):
                yield os.path.relpath(os.path.join(pasta, a), RAIZ)


def ancora(titulo):
    """Mesma regra do GitHub: minusculas, sem pontuacao, espacos viram '-'."""
    t = titulo.strip().lower()
    t = "".join(c for c in t if c.isalnum() or c in " -_" or unicodedata.category(c).startswith("L"))
    return t.replace(" ", "-")


def ancoras_de(md):
    texto = ler(md)
    texto = re.sub(r"```.*?```", "", texto, flags=re.S)
    return {ancora(re.sub(r"[`*]", "", t)) for t in re.findall(r"^#+\s+(.*)$", texto, re.M)}


def conferir_links():
    n = 0
    for md in arquivos_md():
        texto = re.sub(r"```.*?```", "", ler(md), flags=re.S)
        for alvo in re.findall(r"\]\(([^)\s]+)\)", texto):
            if re.match(r"^(https?:|mailto:)", alvo):
                continue
            n += 1
            caminho, _, secao = unquote(alvo).partition("#")
            destino = os.path.normpath(os.path.join(os.path.dirname(md), caminho)) if caminho else md
            if not os.path.exists(os.path.join(RAIZ, destino)):
                erros.append("%s: link quebrado -> %s" % (md, alvo))
            elif secao and destino.endswith(".md") and secao not in ancoras_de(destino):
                erros.append("%s: âncora inexistente -> %s" % (md, alvo))
    return n


def conferir_make():
    alvos = set(re.findall(r"^([a-zA-Z0-9_-]+):", ler("Makefile"), re.M))
    casos = set(re.findall(r"^(\d+)\)", ler("scripts/conferir.sh"), re.M))
    n = 0
    for md in arquivos_md():
        for alvo in re.findall(r"\bmake ([a-z][a-z0-9_-]*)", ler(md)):
            if alvo in ("is", "the", "sure", "git", "target"):  # "apt install make git", "No rule to make target"
                continue
            n += 1
            if alvo not in alvos:
                erros.append("%s: `make %s` não existe no Makefile" % (md, alvo))
        for e in re.findall(r"make (?:conferir [el]|gabarito l)=(\d+)", ler(md)):
            if e not in casos:
                erros.append("%s: `l=%s` sem caso no scripts/conferir.sh" % (md, e))
    return n


def conferir_trilha():
    trilha = ler("tests/seguir_trilha.py")
    for lab in sorted(os.listdir(os.path.join(RAIZ, "labs"))):
        if "labs/%s/README.md" % lab not in trilha:
            erros.append("tests/seguir_trilha.py: falta o lab %s na TRILHA" % lab)


# docker falso: responde so o que o make conferir pergunta, sem subir nada
DOCKER_FALSO = r"""#!/bin/sh
#   DOCKER_FALSO=desligado  o Docker nao responde
#   DOCKER_FALSO=vazio      o banco aceita conexoes, mas nenhum lab foi feito
[ "$DOCKER_FALSO" = desligado ] && exit 1
case "$1" in
  inspect) echo running; exit 0 ;;
  exec) case " $* " in *" pg_isready "*) exit 0 ;; esac ;;
esac
exit 1
"""

# (docker falso, argumentos do make, como a ultima linha comeca: expressao regular)
SAIDAS = [
    ("vazio", ["e=1"], r"\d+ ite(m|ns) a corrigir\."),
    ("vazio", ["l=1"], r"\d+ ite(m|ns) a corrigir\."),
    ("desligado", ["e=1"], r"❌ o banco não está no ar"),
    ("vazio", ["e=9"], r"uso: make conferir e="),
    ("vazio", [], r"uso: make conferir e="),
]


def make(*args, **kw):
    return subprocess.run(["make", "--no-print-directory"] + list(args), cwd=RAIZ, stdin=subprocess.DEVNULL,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=120, **kw)


def ultima_linha(saida):
    """A linha que a Jornada mostra: a ultima nao vazia, sem cores e sem o aviso do make."""
    linhas = [l.strip() for l in re.sub(r"\x1b\[[0-9;]*m", "", saida).splitlines()]
    linhas = [l for l in linhas if l and not re.match(r"make(\[\d+\])?: (\*\*\*|Entering|Leaving)", l)]
    return linhas[-1] if linhas else ""


def conferir_make_conferir():
    for arg in ("e=2", "l=2"):
        if "scripts/conferir.sh 2" not in make("-n", "conferir", arg).stdout:
            erros.append("Makefile: `make conferir %s` não chama scripts/conferir.sh 2" % arg)
    with tempfile.TemporaryDirectory() as pasta:
        with open(os.path.join(pasta, "docker"), "w") as fh:
            fh.write(DOCKER_FALSO)
        os.chmod(os.path.join(pasta, "docker"), 0o755)
        for modo, args, esperado in SAIDAS:
            env = dict(os.environ, PATH=pasta + os.pathsep + os.environ.get("PATH", ""), DOCKER_FALSO=modo)
            proc = make("conferir", *args, env=env)
            ultima = ultima_linha(proc.stdout)
            rotulo = " ".join(["make conferir"] + args)
            if proc.returncode == 0:
                erros.append("%s (docker %s): deveria falhar, e passou" % (rotulo, modo))
            if not re.match(esperado, ultima):
                erros.append("%s (docker %s): a última linha deveria ser %r, mas é %r" % (rotulo, modo, esperado, ultima))
    return 2 + len(SAIDAS)


def main():
    nl = conferir_links()
    nm = conferir_make()
    conferir_trilha()
    nc = conferir_make_conferir()
    if erros:
        print("%s❌ %d problema(s):%s" % (R, len(erros), F))
        for e in erros:
            print("   " + e)
        return 1
    print("%s✅ documentação coerente: %d links e %d comandos make conferidos; %d chamadas do make conferir.%s"
          % (V, nl, nm, nc, F))
    return 0


if __name__ == "__main__":
    sys.exit(main())
