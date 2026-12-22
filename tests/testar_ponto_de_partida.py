# -*- coding: utf-8 -*-
"""
Confere o make ponto-de-partida com o make conferir e o make status.

Ferramenta de quem MANTEM o repositorio. Roda sem banco e sem Docker: os
scripts do curso sao os de verdade, e o que e dublado e o `docker` e as
ferramentas de dentro do container (psql, gpg, pg_dump...), sobre uma pasta
temporaria. A prova com o banco de verdade esta em
scripts/testar_conferencias.sh.

    python3 tests/testar_ponto_de_partida.py [pasta do repositorio]
"""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

# ------------------------------------------------------------------ dubles
DUBLE = r'''#!/usr/bin/env python3
import json, os, re, shutil, subprocess, sys

SB = os.environ["DUBLE"]
CONT = os.path.join(SB, "cont")
ESTADO = os.path.join(CONT, "estado.json")
NOVO = dict(schema=False, funcs=False, lanc=False, dados=False, idx=False, mensal=False,
            cifrada=False, papeis=False, visao=False, ssl=False, ssl_conf=False, restaurado=False)


def ler():
    try:
        with open(ESTADO) as fh:
            return json.load(fh)
    except OSError:
        return dict(NOVO)


def gravar(e):
    with open(ESTADO, "w") as fh:
        json.dump(e, fh)


def caminhos(s):
    s = s.replace("/cofre", "\0C").replace("/backup", "\0B")
    return s.replace("\0C", CONT + "/cofre").replace("\0B", CONT + "/backup")


def desconhecido(o_que):
    with open(os.path.join(SB, "desconhecido"), "a") as fh:
        fh.write(o_que + "\n")
    sys.exit(1)


def sim(v):
    print("t" if v else "f")
    sys.exit(0)


def responde(v):
    print(v)
    sys.exit(0)


def arquivo_sql(e, nome):
    if nome == "01_schema.sql":
        e.update(schema=True, lanc=True, funcs=False, dados=False, idx=False, mensal=True,
                 cifrada=False, visao=False, papeis=False)
    elif nome == "02_transferencia.sql":
        e["funcs"] = True
    elif nome == "03_carga.sql":
        e["dados"] = True
    elif nome == "04_indices.sql":
        e["idx"] = True
    elif nome == "01_perfis.sql":
        e["papeis"] = True
    elif nome == "02_visao_atendimento.sql":
        if os.environ.get("CORTA_VISAO"):
            sys.exit(3)
        e["visao"] = True
    else:
        desconhecido("psql -f " + nome)
    gravar(e)
    sys.exit(0)


def psql(args, entrada):
    e = ler()
    banco, comando, arquivo, conexao = "banco_sudoers", None, None, ""
    i = 0
    while i < len(args):
        a = args[i]
        if a == "-d":
            banco = args[i + 1]; i += 1
        elif a in ("-c", "-Atc"):
            comando = args[i + 1]; i += 1
        elif a == "-f":
            arquivo = args[i + 1]; i += 1
        elif a in ("-U", "-v", "-P"):
            i += 1
        elif a.startswith("host="):
            conexao = a
        i += 1
    if conexao:
        certo = e["ssl"] and os.path.exists(CONT + "/cofre/ac/ac.crt") and os.path.exists(CONT + "/pgdata/tls/servidor.crt")
        if not certo:
            sys.exit(2)
        responde("1")
    if arquivo:
        arquivo_sql(e, os.path.basename(arquivo))
    if comando is None:
        texto = sys.stdin.read() if entrada else ""
        if "DO $$" in texto:
            if e["schema"] and e["funcs"] and e["lanc"]:
                responde("ERROR:  RESULTADO:ok")
            sys.exit(3)
        if "ADD COLUMN" in texto:
            if e["cifrada"] and "IF NOT EXISTS renda_cifrada" not in texto:
                sys.exit(3)          # column "renda_cifrada" already exists
            e["cifrada"] = True
            gravar(e)
            if os.environ.get("CORTA_RENDA"):
                sys.exit(3)          # a restauracao cai no meio da cifragem
            e["mensal"] = False
            gravar(e)
            sys.exit(0)
        desconhecido("psql com entrada: " + texto[:200])
    q = " ".join(comando.split())
    if q.startswith("ALTER SYSTEM SET ssl = on"):
        e["ssl_conf"] = True; gravar(e); sys.exit(0)
    if q.startswith("ALTER SYSTEM SET ssl_"):
        sys.exit(0)
    if "pg_reload_conf" in q:
        e["ssl"] = e["ssl_conf"]; gravar(e); responde("t")
    if q.startswith("DROP TABLE banco.lancamentos"):
        e["lanc"] = False; gravar(e); sys.exit(0)
    if banco == "banco_restaurado":
        if not e["restaurado"]:
            sys.exit(2)
        if q == "SELECT true":
            responde("t")
    integro = e["schema"] and e["funcs"] and (e["lanc"] or banco == "banco_restaurado")
    if "banco.auditoria()" in q and q.startswith("SELECT string_agg"):
        if not integro:
            sys.exit(1)
        responde("|0")
    if q == "SHOW ssl":
        responde("on" if e["ssl"] else "off")
    if "current_setting('ssl')" in q:
        sim(e["ssl"])
    if q == "SHOW server_version":
        responde("16.0")
    if "pg_size_pretty" in q:
        responde("200 MB")
    if "pg_hba_file_rules" in q:
        with open(CONT + "/pgdata/pg_hba.conf") as fh:
            sim(any(l.startswith("hostnossl") and "reject" in l for l in fh))
    if "FROM pg_tables" in q:
        if "count(*) = 4" in q:
            sim(e["schema"] and e["lanc"])
        responde(("4" if e["lanc"] else "3") if e["schema"] else "0")
    if "FROM banco.lancamentos" in q:
        if not (e["schema"] and e["lanc"]):
            sys.exit(1)
        if ">= 800000" in q:
            sim(e["dados"])
        responde("812004" if e["dados"] else "0")
    if "FROM pg_indexes" in q:
        responde("1" if e["idx"] and e["lanc"] else "0")
    if "FROM pg_index i" in q:
        sim(e["idx"] and e["lanc"])
    if "FROM pg_constraint" in q:
        sim(e["schema"])
    if "has_" in q and "_privilege" in q:
        sim(e["papeis"])
    if "rolcreaterole" in q:
        sim(e["papeis"])
    if "FROM pg_roles" in q:
        if "count(*) >= 3" in q:
            sim(e["papeis"])
        responde("7" if e["papeis"] else "0")
    if "to_regprocedure" in q:
        sim(e["funcs"])
    if "to_regclass('banco.vw_atendimento_transferencias')" in q:
        sim(e["visao"])
    if "information_schema.columns" in q:
        if "vw_atendimento" in q:
            sim(True)
        if "renda_cifrada" in q and "renda_mensal" in q:
            sim(e["cifrada"] and not e["mensal"])
        sim(e["cifrada"] if "renda_cifrada" in q else e["mensal"])
    if "pgp_sym_decrypt" in q:
        responde("1000.00" if e["cifrada"] else "")
    desconhecido("psql -c " + q)


def docker(args):
    if args[0] == "inspect":
        responde("running")
    if args[0] == "ps":
        responde("abc")
    if args[0] == "volume":
        responde("database_engineer_banco_cofre") if args[1] == "ls" else sys.exit(0)
    if args[0] == "compose":
        if "config" in args:
            responde("name: database_engineer_banco")
        if "down" in args and "-v" in args:
            shutil.rmtree(CONT)
            prepara()
        sys.exit(0)
    if args[0] != "exec":
        desconhecido("docker " + " ".join(args))
    i, entrada = 1, False
    while args[i].startswith("-"):
        if args[i] == "-i":
            entrada = True
        elif args[i] in ("-u", "-e"):
            i += 1
        i += 1
    cmd = args[i + 1:]
    if cmd[0] == "pg_isready":
        sys.exit(0)
    if cmd[0] == "psql":
        psql(cmd[1:], entrada)
    env = dict(os.environ, PATH=os.path.join(SB, "dentro") + os.pathsep + os.environ["PATH"],
               PGDATA=CONT + "/pgdata")
    sys.exit(subprocess.run([cmd[0]] + [caminhos(a) for a in cmd[1:]], env=env,
                            stdin=None if entrada else subprocess.DEVNULL).returncode)


def prepara():
    for d in ("cofre", "backup", "pgdata"):
        os.makedirs(os.path.join(CONT, d), exist_ok=True)
    with open(CONT + "/pgdata/pg_hba.conf", "w") as fh:
        fh.write("host all all all scram-sha-256\n")


def opcao(args, nome):
    return args[args.index(nome) + 1] if nome in args else None


def main():
    nome, args = os.path.basename(sys.argv[0]), sys.argv[1:]
    if nome == "docker":
        docker(args)
    if nome == "psql":
        psql(args, True)
    if nome == "pg_dump":
        print("dump")
    elif nome == "pg_dumpall":
        with open(opcao(args, "-f"), "w") as fh:
            fh.write("globais\n")
    elif nome == "gpg":
        if not os.path.exists(opcao(args, "--passphrase-file")):
            sys.exit(2)
        if "--symmetric" in args:
            with open(opcao(args, "-o"), "w") as fh:
                fh.write(sys.stdin.read())
        else:
            with open(args[-1]) as fh:
                sys.stdout.write(fh.read())
    elif nome == "pg_restore":
        sys.stdin.read()
        if "-d" in args:
            e = ler(); e["restaurado"] = True; gravar(e)
    elif nome in ("createdb", "dropdb"):
        e = ler(); e["restaurado"] = False; gravar(e)
    elif nome == "openssl":
        saidas = [opcao(args, o) for o in ("-keyout", "-out")]
        for s in saidas:
            if s:
                with open(s, "w") as fh:
                    fh.write("x\n")
        if args[0] == "rand":
            print("chave-de-teste")


main()
'''

FERRAMENTAS = ["psql", "gpg", "pg_dump", "pg_dumpall", "pg_restore", "createdb", "dropdb", "openssl"]
COPIAR = ["Makefile", ".env.example", "docker-compose.yml", "scripts", "labs", "cenarios", "templates", "modelo"]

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


class Curso:
    """Uma copia do curso com o banco dublado, vazio."""

    def __init__(self):
        self.sb = tempfile.mkdtemp(prefix="ponto-")
        self.repo = os.path.join(self.sb, "repo")
        os.makedirs(os.path.join(self.repo, "entregas"))
        for x in COPIAR:
            origem, destino = os.path.join(RAIZ, x), os.path.join(self.repo, x)
            (shutil.copytree if os.path.isdir(origem) else shutil.copy)(origem, destino)
        for pasta, nomes in (("bin", ["docker"]), ("dentro", FERRAMENTAS)):
            os.makedirs(os.path.join(self.sb, pasta))
            for n in nomes:
                alvo = os.path.join(self.sb, pasta, n)
                with open(alvo, "w") as fh:
                    fh.write(DUBLE)
                os.chmod(alvo, 0o755)
        for d in ("cofre", "backup", "pgdata"):
            os.makedirs(os.path.join(self.sb, "cont", d))
        with open(os.path.join(self.sb, "cont", "pgdata", "pg_hba.conf"), "w") as fh:
            fh.write("host all all all scram-sha-256\n")
        self.env = {k: v for k, v in os.environ.items()
                    if k not in ("CI", "SIM", "MAKEFLAGS", "MFLAGS", "MAKELEVEL", "COMPOSE_PROJECT_NAME")}
        self.env.update(PATH=os.path.join(self.sb, "bin") + os.pathsep + os.environ["PATH"], DUBLE=self.sb)

    def rodar(self, comando, **extra):
        p = subprocess.run(comando, cwd=self.repo, env=dict(self.env, **extra), stdin=subprocess.DEVNULL,
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=120)
        return p.returncode, re.sub(r"\x1b\[[0-9;]*m", "", p.stdout)

    def make(self, *args, **extra):
        return self.rodar(["make", "--no-print-directory"] + list(args), **extra)

    def passa(self, etapa):
        return self.make("conferir", "e=%s" % etapa)[0] == 0

    def marcadas(self):
        saida = self.make("status")[1]
        return {int(e) for m, e in re.findall(r"(✅|⬜)\s+etapa (\d+)", saida) if m == "✅"}

    def banco(self):
        caminho = os.path.join(self.sb, "cont", "estado.json")
        if not os.path.exists(caminho):
            return {"cifrada": False, "mensal": False}
        with open(caminho) as fh:
            return json.load(fh)

    def hba(self):
        with open(os.path.join(self.sb, "cont", "pgdata", "pg_hba.conf")) as fh:
            return fh.read()

    def fim(self):
        caminho = os.path.join(self.sb, "desconhecido")
        if os.path.exists(caminho):
            with open(caminho) as fh:
                confere(False, "o duble não conhece: " + fh.read()[:600])
        shutil.rmtree(self.sb)

    # ---------------------------------- o que o aluno faz, pelos roteiros
    def servidor(self, comando):
        rc, saida = self.rodar(["docker", "exec", "-u", "postgres", "dbb_producao", "bash", "-eo", "pipefail", "-c", comando])
        confere(rc == 0, "o passo do aluno falhou: %s: %s" % (comando, saida[-300:]))

    def sql(self, arquivo):
        rc, saida = self.make("sql", "f=" + arquivo)
        confere(rc == 0, "o passo do aluno falhou: %s: %s" % (arquivo, saida[-300:]))

    def lab1(self):
        for f in ("01_schema", "02_transferencia", "03_carga", "04_indices"):
            self.sql("labs/1_modelagem/sql/%s.sql" % f)

    def copia_isolada(self):     # secoes 2.2 e 2.5
        self.servidor("mkdir -p /backup/dumps; pg_dumpall --globals-only -f /backup/dumps/globais.sql; "
                      "createdb banco_restaurado; pg_dump | pg_restore -d banco_restaurado")

    def backup_cifrado(self):    # secao 2.8
        self.servidor("openssl rand -base64 32 > /cofre/chave_backup; pg_dump | gpg --symmetric "
                      "--passphrase-file /cofre/chave_backup -o /backup/dumps/banco_sudoers.dump.gpg")

    def tls_sem_a_regra(self):   # secao 2.10, ate o ALTER SYSTEM
        self.servidor('mkdir -p /cofre/ac "$PGDATA/tls"; : > /cofre/ac/ac.crt; : > /cofre/ac/ac.key; '
                      ': > "$PGDATA/tls/servidor.crt"; psql -c "ALTER SYSTEM SET ssl = on"; '
                      'psql -c "SELECT pg_reload_conf()"')

    def regra_tls(self):         # secao 2.10, o fim
        self.servidor('sed -i "1i hostnossl all all all reject" "$PGDATA/pg_hba.conf"')

    def renda(self):             # secao 2.11
        self.servidor("openssl rand -base64 32 > /cofre/chave_campos")
        p = subprocess.run(["docker", "exec", "-i", "dbb_producao", "psql"], cwd=self.repo, env=self.env,
                           input="ALTER TABLE clientes ADD COLUMN renda_cifrada bytea;", text=True)
        confere(p.returncode == 0, "o passo do aluno falhou: cifrar a renda")

    def lab3(self):
        for f in ("01_perfis", "02_visao_atendimento"):
            self.sql("labs/3_governanca/sql/%s.sql" % f)

    def entregas(self):
        curto = "resposta inventada"
        # o ADR precisa de volume para nao parecer o modelo em branco
        longo = curto + " para o teste da conferencia, escrita so para dar volume ao texto desta prova" * 2
        destino = os.path.join(self.repo, "entregas")
        for nome in os.listdir(os.path.join(self.repo, "templates")):
            with open(os.path.join(self.repo, "templates", nome), encoding="utf-8") as fh:
                corpo = re.sub(r"\(preencha[^)]*\)", longo if nome == "adr.md" else curto, fh.read())
            with open(os.path.join(destino, nome), "w", encoding="utf-8") as fh:
                fh.write(corpo)
        with open(os.path.join(destino, "meu_modelo.dbml"), "w") as fh:
            fh.write("".join("Table t%d {\n  id int\n}\n" % n for n in range(1, 5))
                     + "Ref: t1.id > t2.id\nRef: t3.id > t4.id\n")


def nao_contam(c, etapas, quando):
    marcadas = c.marcadas()
    for e in etapas:
        confere(not c.passa(e), "conferir: a etapa %d conta %s" % (e, quando))
        confere(e not in marcadas, "status: a etapa %d aparece feita %s" % (e, quando))


def contam(c, etapas, quando):
    marcadas = c.marcadas()
    for e in etapas:
        rc, saida = c.make("conferir", "e=%d" % e)
        confere(rc == 0, "conferir: a etapa %d não conta %s: %s"
                % (e, quando, " | ".join(l.strip() for l in saida.splitlines() if "❌" in l)[:300]))
        confere(e in marcadas, "status: a etapa %d não aparece feita %s" % (e, quando))


def prerequisito(c, lab, quando):
    confere(c.make("conferir", "l=%d" % lab)[0] == 0, "conferir: l=%d (pré-requisito) não passa %s" % (lab, quando))


# ------------------------------------------------------------------- casos
def caiu_no_meio(c):
    rc, _ = c.make("ponto-de-partida", "l=2", CORTA_RENDA="1")
    confere(rc != 0, "a restauração cortada deveria falhar")
    rc, saida = c.make("ponto-de-partida", "l=2")
    confere(rc == 0, "rodar de novo depois do corte falhou: " + saida[-300:])
    confere(c.banco()["cifrada"] and not c.banco()["mensal"], "depois do corte, a renda não ficou cifrada")
    nao_contam(c, [2, 4, 5, 6], "depois de uma restauração cortada no meio do Lab 2")
    prerequisito(c, 1, "depois do corte")
    prerequisito(c, 2, "depois do corte")


def caiu_no_lab3(c):
    confere(c.make("ponto-de-partida", "l=3", CORTA_VISAO="1")[0] != 0, "o corte no Lab 3 deveria falhar")
    confere(c.make("ponto-de-partida", "l=3")[0] == 0, "rodar de novo depois do corte no Lab 3 falhou")
    nao_contam(c, [2, 4, 5, 6, 9], "depois de uma restauração cortada no meio do Lab 3")


def status_e_prerequisitos(c):
    confere(c.make("ponto-de-partida", "l=3")[0] == 0, "make ponto-de-partida l=3 falhou")
    nao_contam(c, [2, 4, 5, 6, 9], "com o banco do ponto de partida")
    for lab in (1, 2, 3):
        prerequisito(c, lab, "com o banco do ponto de partida")
    c.entregas()
    contam(c, [1, 3, 7, 8, 10], "com os entregáveis, depois do ponto de partida")


def proximo_passo(c):
    confere(c.make("ponto-de-partida", "l=2")[0] == 0, "make ponto-de-partida l=2 falhou")
    c.entregas()
    saida = c.make("status")[1]
    confere("Continue na etapa 9" in saida, "status: o próximo passo não segue adiante (etapa 9)")
    c.lab3()
    saida = c.make("status")[1]
    confere("Continue na etapa 2" in saida and "estão feitas" not in saida,
            "status: com etapas restauradas, não pode dizer que as que contam estão feitas")


def lab2_pela_metade(c):
    c.lab1()
    c.copia_isolada()
    c.backup_cifrado()
    c.tls_sem_a_regra()
    confere(c.make("ponto-de-partida", "l=2")[0] == 0, "l=2 de quem parou na seção 2.10 falhou")
    confere(c.banco()["cifrada"] and not c.banco()["mensal"], "parou na 2.10: o Lab 2 ficou sem a renda cifrada")
    confere("hostnossl" in c.hba(), "parou na 2.10: o Lab 2 ficou sem a regra que recusa a conexão sem TLS")
    contam(c, [2, 4, 5], "para quem tinha feito antes de parar na seção 2.10")
    nao_contam(c, [6], "para quem parou na seção 2.10")
    prerequisito(c, 2, "para quem parou na seção 2.10")


def so_faltou_a_6(c):
    c.lab1()
    c.copia_isolada()
    c.backup_cifrado()
    confere(c.make("ponto-de-partida", "l=2")[0] == 0, "l=2 de quem só faltou na etapa 6 falhou")
    contam(c, [2, 4, 5], "para quem só faltou na etapa 6")
    nao_contam(c, [6], "para quem só faltou na etapa 6")


def parou_no_incidente(c):
    c.lab1()
    c.copia_isolada()
    rc, _ = c.rodar(["docker", "exec", "dbb_producao", "psql", "-c", "DROP TABLE banco.lancamentos"])
    confere(rc == 0 and not c.passa(4), "com o extrato apagado a etapa 4 não deveria passar")
    confere(c.make("ponto-de-partida", "l=1")[0] == 0, "l=1 depois do incidente falhou")
    nao_contam(c, [4], "porque a Liga devolveu a produção")


def fez_tudo(c):
    c.lab1()
    c.copia_isolada()
    c.backup_cifrado()
    c.tls_sem_a_regra()
    c.regra_tls()
    c.renda()
    c.lab3()
    rc, saida = c.make("ponto-de-partida", "l=3")
    confere(rc == 0 and "A Liga restaurou" not in saida, "com tudo feito, nada é restaurado")
    contam(c, [2, 4, 5, 6, 9], "para quem fez tudo")


def limpar_zera(c):
    confere(c.make("ponto-de-partida", "l=2")[0] == 0, "make ponto-de-partida l=2 falhou")
    confere(c.make("limpar", "SIM=1")[0] == 0, "make limpar falhou")
    c.lab1()
    c.copia_isolada()
    c.backup_cifrado()
    c.tls_sem_a_regra()
    c.regra_tls()
    contam(c, [2, 4, 5, 6], "para quem fez depois do make limpar")


CASOS = [caiu_no_meio, caiu_no_lab3, status_e_prerequisitos, proximo_passo, lab2_pela_metade,
         so_faltou_a_6, parou_no_incidente, fez_tudo, limpar_zera]


def main():
    for caso in CASOS:
        curso = Curso()
        antes = len(falhas)
        try:
            caso(curso)
        finally:
            curso.fim()
        print("  %s %s" % ("✅" if len(falhas) == antes else "❌", caso.__name__.replace("_", " ")))
    if falhas:
        print("%s❌ ponto de partida: %d problema(s), %d certo(s).%s" % (R, len(falhas), certos, F))
        return 1
    print("%s✅ ponto de partida: %d certos.%s" % (V, certos, F))
    return 0


if __name__ == "__main__":
    sys.exit(main())
