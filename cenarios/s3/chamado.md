# Mudança sem janela

**De:** Diego, da Engenharia de Dados

Precisamos saber por qual **canal** cada transferência chegou. A migração está em `chamados/s3.sh`
e funciona num banco parado. Na produção não há janela: o aplicativo transfere o tempo todo, e um
pedido que espera mais de 1,5 segundo por uma trava é erro na tela do cliente.

**O que precisa estar certo, ao fim do script:**

* `banco.transferencias` com a coluna `canal` (`text NOT NULL`, padrão `'app'`), aceitando só
  `app`, `agencia` ou `parceiro`;
* um índice válido em `(canal, solicitada_em)`;
* o script termina sem erro, e **nenhum** pedido do aplicativo falha enquanto ele roda, mesmo com
  uma transação demorada aberta na tabela.

O script roda **dentro** do servidor (`make bash`, `bash /repo/chamados/s3.sh`) no banco da
variável `BANCO`. O `make conferir c=s3` **recria o cham_s3** do zero, põe o aplicativo para
transferir e roda o seu script: pode testar à vontade antes. O banco dos labs não é tocado.
