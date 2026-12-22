**Dica 2: o que está errado.** O `ALTER TABLE` precisa de uma trava exclusiva. Enquanto
espera por ela, **todo mundo que chega depois entra na fila atrás dele**. Dê a ele um
`lock_timeout` curto (menor que a paciência do aplicativo) e tente de novo até conseguir. O
`CREATE INDEX` comum bloqueia as gravações enquanto roda e enquanto espera: existe a forma
`CONCURRENTLY` (uma por comando, fora de transação). A restrição pode ser criada `NOT VALID` e
validada depois, sem parar as gravações.
