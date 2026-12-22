# A tabela que só cresce

**De:** Mariana, da Plataforma

A tabela `banco.contas` tem 600 linhas e ocupa cada vez mais disco, e as consultas de saldo estão
ficando lentas. O `VACUUM` automático deveria dar conta disso, e não está dando. O aplicativo não
pode parar.

**O que precisa estar certo:**

* o que impede a limpeza deixa de impedir;
* a tabela volta a ser limpa sozinha;
* o lixo acumulado (as versões mortas das linhas) sai agora;
* **sem** travar a tabela: `VACUUM FULL` e `CLUSTER` não valem.

Tudo acontece no banco **cham_p1**, uma cópia pequena do Banco Sudoers criada só para este chamado.
O banco dos labs não é tocado.
