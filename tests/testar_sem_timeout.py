# -*- coding: utf-8 -*-
"""
Confere o limite de tempo do make conferir c=j3 e c=s3 numa maquina sem o
comando timeout (o macOS nao o traz).

Ferramenta de quem MANTEM o repositorio. Roda sem banco e sem Docker: os
scripts do curso sao os de verdade, o `docker` e dublado, e o PATH so tem as
ferramentas listadas aqui.

    python3 tests/testar_sem_timeout.py [pasta do repositorio]
"""
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time

DUBLE = r'''
import os, signal, sys

SB = os.environ["DUBLE"]
args = sys.argv[1:]
if args[0] != "exec":
    sys.exit(1)
i, env = 1, {}
while args[i].startswith("-"):
    if args[i] == "-e":
        nome, _, valor = args[i + 1].partition("=")
        env[nome] = valor
    if args[i] in ("-u", "-e"):
        i += 1
    i += 1
cmd = args[i + 1:]

if cmd[0] == "psql":
    if "-c" in cmd:
        print("t")
    elif "'fax'" in sys.stdin.read():
        sys.exit(1)                      # a restricao recusa o quarto canal
    sys.exit(0)
if cmd[0] != "bash":
    sys.exit(0)
if cmd[1] == "-c":                       # o aplicativo do s3: falhas e pedidos
    print("0 10")
    sys.exit(0)

# daqui em diante, o script do aluno
modo, banco_ruim = os.environ["MODO"], env.get("BANCO") == "cham_j3_nao_existe"
with open(os.path.join(SB, "scripts_rodados"), "a") as fh:
    fh.write("%d\n" % os.getpid())
if modo in ("trava", "teimoso") or (modo == "trava_na_falha" and banco_ruim):
    if modo == "teimoso":
        signal.signal(signal.SIGTERM, signal.SIG_IGN)
    os.execvp("sleep", ["sleep", "60"])
if modo == "sai124":
    sys.exit(124)
sys.exit(1 if modo == "erro" or banco_ruim else 0)
'''

FERRAMENTAS = ["bash", "sh", "make", "sed", "cat", "date", "tail", "head", "grep", "cut", "tr", "sleep",
               "mktemp", "rm", "seq", "cp", "mkdir", "chmod", "cmp", "cksum", "dirname", "awk"]
COPIAR = ["Makefile", ".env.example", "docker-compose.yml", "scripts", "cenarios"]

RAIZ = os.path.abspath(sys.argv[1] if len(sys.argv) > 1
                       else os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
V, R, F = "\033[92m", "\033[91m", "\033[0m"
falhas, certos = [], 0


def confere(condicao, texto):
    global certos
    if condicao:
        certos += 1
    else:
        falhas.append(texto)
        print("  %s❌%s %s" % (R, F, texto))


def vivo(pid):
    try:
        os.kill(pid, 0)
        return True
    except OSError:
        return False


class Curso:
    """Uma copia do curso com os chamados j3 e s3 abertos e o docker dublado."""

    def __init__(self):
        self.sb = tempfile.mkdtemp(prefix="sem-timeout-")
        self.repo = os.path.join(self.sb, "repo")
        os.makedirs(self.repo)
        for x in COPIAR:
            origem, destino = os.path.join(RAIZ, x), os.path.join(self.repo, x)
            (shutil.copytree if os.path.isdir(origem) else shutil.copy)(origem, destino)
        for pasta in (".cenarios", "chamados"):
            os.makedirs(os.path.join(self.repo, pasta), exist_ok=True)
        binarios = os.path.join(self.sb, "bin")
        os.makedirs(binarios)
        for nome in FERRAMENTAS:
            os.symlink(shutil.which(nome), os.path.join(binarios, nome))
        with open(os.path.join(binarios, "docker"), "w") as fh:
            fh.write("#!%s\n%s" % (sys.executable, DUBLE))
        os.chmod(os.path.join(binarios, "docker"), 0o755)
        self.env = {k: v for k, v in os.environ.items()
                    if k not in ("MAKEFLAGS", "MFLAGS", "MAKELEVEL", "LIMITE_SQL", "LIMITE_SCRIPT")}
        self.env.update(PATH=binarios, DUBLE=self.sb)

    def rodados(self):
        try:
            with open(os.path.join(self.sb, "scripts_rodados")) as fh:
                return [int(x) for x in fh.read().split()]
        except OSError:
            return []

    def comecar(self, c, modo, limite):
        for resto in (os.path.join(self.sb, "scripts_rodados"), os.path.join(self.repo, ".cenarios", c + ".resolvido")):
            if os.path.exists(resto):
                os.remove(resto)
        for nome in (".cenarios/%s.aberto" % c, "chamados/%s.sh" % c):
            with open(os.path.join(self.repo, nome), "w") as fh:
                fh.write("inventado\n")
        env = dict(self.env, MODO=modo)
        if limite:
            env["LIMITE_SCRIPT"] = str(limite)
        # sessao propria: o Ctrl-C do teste e a limpeza so alcancam o que ele abriu
        return subprocess.Popen(["make", "--no-print-directory", "conferir", "c=" + c], cwd=self.repo, env=env,
                                stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                text=True, start_new_session=True)

    def conferir(self, c, modo, limite=None):
        inicio = time.time()
        p = self.comecar(c, modo, limite)
        try:
            saida = p.communicate(timeout=30)[0]
        except subprocess.TimeoutExpired:
            os.killpg(p.pid, signal.SIGKILL)
            saida = p.communicate()[0]
            confere(False, "%s %s: o make conferir não terminou em 30 s" % (c, modo))
        saida = re.sub(r"\x1b\[[0-9;]*m", "", saida)
        resolvido = os.path.exists(os.path.join(self.repo, ".cenarios", c + ".resolvido"))
        return p.returncode, saida, resolvido, time.time() - inicio

    def caso(self, c, modo, limite, aprova, frase, scripts):
        rotulo = "%s %s" % (c, modo)
        rc, saida, resolvido, levou = self.conferir(c, modo, limite)
        confere((rc == 0) == aprova and resolvido == aprova,
                "%s: devia %s: rc=%s\n%s" % (rotulo, "aprovar" if aprova else "reprovar", rc, saida))
        confere(frase in saida, "%s: faltou a frase «%s»\n%s" % (rotulo, frase, saida))
        confere(("não terminou" in saida) == ("não terminou" in frase), "%s: limite de tempo trocado" % rotulo)
        confere(not re.search(r"Terminated|Killed|Terminado|command not found", saida),
                "%s: aviso do shell na tela\n%s" % (rotulo, saida))
        rodados = self.rodados()
        confere(len(rodados) == scripts, "%s: o script rodou %d vez(es), não %d" % (rotulo, len(rodados), scripts))
        confere(not any(vivo(p) for p in rodados), "%s: o docker exec do script ficou vivo" % rotulo)
        if limite and "não terminou" in frase:
            confere(levou >= limite, "%s: cortou antes do limite (%.1f s)" % (rotulo, levou))

    def ctrl_c(self):
        p = self.comecar("s3", "trava", 60)
        fim = time.time() + 15
        while not self.rodados() and time.time() < fim:
            time.sleep(0.1)
        rodados = self.rodados()
        time.sleep(0.5)
        os.killpg(p.pid, signal.SIGINT)
        fim = time.time() + 5
        while any(vivo(x) for x in rodados) and time.time() < fim:
            time.sleep(0.1)
        confere(bool(rodados) and not any(vivo(x) for x in rodados), "Ctrl-C: o docker exec do script ficou vivo")
        try:
            os.killpg(p.pid, signal.SIGKILL)   # o resto da sessao que o teste abriu
        except OSError:
            pass
        p.communicate()

    def fim(self):
        shutil.rmtree(self.sb)


def main():
    curso = Curso()
    try:
        confere(shutil.which("timeout", path=curso.env["PATH"]) is None, "o PATH do teste tem o comando timeout")
        curso.caso("j3", "ok", None, True, "Chamado j3 resolvido", 2)
        curso.caso("s3", "ok", None, True, "Chamado s3 resolvido", 1)
        curso.caso("j3", "erro", None, False, "o script falhou com o banco bom", 2)
        curso.caso("s3", "erro", None, False, "o seu script terminou com erro", 1)
        curso.caso("j3", "sai124", 1, False, "o script falhou com o banco bom", 2)
        curso.caso("j3", "trava", 2, False, "o script não terminou em 2 s", 1)
        curso.caso("j3", "trava_na_falha", 2, False, "com um banco que não existe, o script não terminou em 2 s", 2)
        curso.caso("s3", "trava", 2, False, "o seu script não terminou em 2 s", 1)
        curso.caso("s3", "teimoso", 1, False, "o seu script não terminou em 1 s", 1)
        curso.ctrl_c()
    finally:
        curso.fim()
    if falhas:
        print("❌ limite de tempo sem o comando timeout: %d falha(s), %d certo(s)." % (len(falhas), certos))
        return 1
    print("✅ limite de tempo sem o comando timeout: %d verificações (j3 e s3)." % certos)
    return 0


if __name__ == "__main__":
    sys.exit(main())
