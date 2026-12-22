**Dica 2: o que está errado.** São duas coisas. A tabela foi configurada com
`autovacuum_enabled=false`: ninguém a limpa sozinho. E há uma sessão antiga (uma conciliação) com
uma transação `REPEATABLE READ` aberta: enquanto o retrato dela existir, o `VACUUM` é obrigado a
guardar as versões antigas das linhas, mesmo que rode.
