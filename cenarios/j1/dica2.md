**Dica 2: o que está errado.** Uma sessão do aplicativo começou uma transação, alterou a linha
da conta 10 e nunca fez `COMMIT` nem `ROLLBACK`: o estado dela é `idle in transaction`. Quem
tenta mexer na mesma linha fica na fila. O relatório também é uma sessão antiga, mas está
`active` e não bloqueia ninguém: não é ele.
