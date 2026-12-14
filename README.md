# The Flight of the Bubble — Sky Trials

Um arcade em Lua e LÖVE que amplia o **Go Bubble!** original. Cruze o céu, desvie de cometas, aviões e foguetes e colecione anéis para multiplicar os pontos. A sequência chega até ×5. Perder um anel ou bater zera a sequência.

- **Voo livre** — sobreviva enquanto a velocidade aumenta e tente bater o recorde.
- **Rota diária** — alcance 1.200 m em um percurso que usa a data UTC como semente. O recorde diário é local.
- **Impulso** — atravesse perigos por um instante. O medidor indica quando pode usar de novo.

## Jogar

Na raiz do repositório, com LÖVE 11.x instalado:

```bash
love .
```

Os sprites, cenários e música são do jogo original. O arquivo histórico `go-bubble.love` corresponde à versão antiga. Execute `love .` para jogar **Sky Trials**.

| Controle | Ação |
| --- | --- |
| WASD ou setas | Mover |
| Espaço | Impulso na direção do último movimento |
| 1 / 2 ou mouse | Escolher modo no menu |
| Enter | Selecionar ou repetir |
| Esc | Pausar, continuar ou voltar ao menu pós-partida |
| Q | Voltar ao menu durante a pausa |
| M | Alternar áudio |
