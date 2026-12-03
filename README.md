# Ace of Bones (LÖVE2D)

Poker roguelike de faroeste com caveiras. Sem tiro, sem mapa. Tela 1280x720 (desktop), redimensionável.

## Como rodar
1. Instale o LÖVE 11.x (https://love2d.org).
2. Na pasta do projeto: `love .` (ou arraste a pasta para o love.exe).

## Como jogar
- Mão de 8 cartas (9 com Alforje). Selecione 1–5 para **jogar** ou **descartar** (descartes são separados das mãos: 4 mãos, 3 descartes).
- Caveiras são curingas. Sequência, flush e full house exigem 5 cartas.
- Aposta: **Fold** ($1, ×0.25) · **Call** (vence ×1, perde ×0.5) · **Raise** (+$3; vence ×1.5, perde ×0.4; o fora-da-lei pode desistir).
- Maldição ≥3: caveiras +60 fichas; ≥5: mult ×1.5.
- 11 fora-da-lei, 29 relíquias (máx. 5), 4 amuletos (2 slots), livros de mão (níveis), serviços de baralho na loja.
- **Noites infinitas**: após o 11º, começa a próxima Noite (alvos ×3.5, vingança, mais maldição, menos descartes).
- Dificuldades 0–5, baralhos Padrão/Assombrado/Dourado (desbloqueáveis), corrida diária (seed da data).
- Aposentar-se na loja após limpar uma Noite.

## Estrutura
- `main.lua`, `conf.lua` — entrada, escala e save (`save.txt`)
- `src/core.lua` — regras puras (mãos, pontuação, relíquias, aposta)
- `src/game.lua` — máquina de estados da run
- `src/ui.lua` — interface
- `tests/run_tests.lua` — testes (`luajit tests/run_tests.lua`)

## Balanceamento
Em `src/core.lua`: `TARGETS` (alvos por fora-da-lei) e `NIGHT_MULT` (crescimento por Noite).
