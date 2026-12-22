**Dica 2: o que está errado.** A função trava primeiro a origem e depois o destino. Quando A
paga B e B paga A, cada uma segura uma conta e espera a outra para sempre. Se **todas** as
transferências travarem as contas na mesma ordem (por exemplo, a de menor id primeiro), uma só
espera a outra terminar. Travar a tabela inteira também evita o deadlock, mas faz o banco inteiro
andar em fila.
