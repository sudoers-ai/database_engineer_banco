**Dica 2: o que está errado.** São duas partes. O que é anterior ao backup (inclusive os
aportes, que não estão em nenhuma outra tabela) só existe no dump. O que veio depois não está no
dump, mas pode ser reconstruído: cada transferência gera exatamente um débito na origem e um
crédito no destino, com o mesmo valor e a mesma data (`solicitada_em`). Restaurar o dump por cima
do banco apagaria as transferências novas.
