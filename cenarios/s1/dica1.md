**Dica 1: onde olhar.** Antes de gravar qualquer coisa, meça o que há: quantas linhas
em `transferencias`, o que o backup tem (`pg_restore -l /backup/chamados/s1/madrugada.dump`, no
`make bash`) e até quando ele vai. Restaure-o em `cham_s1_copia` e compare as duas.
