# O backup que diz OK

**De:** Mariana, da Plataforma

O backup noturno do banco termina todo dia com a mensagem **backup OK**. Ontem precisamos dele num
teste e o arquivo não trouxe nada de volta. Descubra o porquê e arrume o script, para nunca mais
confiarmos num backup que não existe.

O script é o arquivo `chamados/j3.sh` (roda **dentro** do servidor:
`make bash` e depois `bash /repo/chamados/j3.sh`). Edite o arquivo no seu editor.

**O que precisa estar certo:**

* o script copia o banco da variável `BANCO` para `$DESTINO/noturno.dump`, no formato `-Fc`;
* esse arquivo, restaurado num banco vazio, traz de volta as tabelas, os dados e as funções;
* quando a cópia falha, o script **termina com erro** e não diz OK.

Tudo acontece no banco **cham_j3**, uma cópia pequena do Banco Sudoers criada só para este chamado,
e as cópias ficam em `/backup/chamados/j3`. O banco dos labs não é tocado.
