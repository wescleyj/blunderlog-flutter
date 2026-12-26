# Padrão visual

Os valores moram em [`lib/ui/theme.dart`](../lib/ui/theme.dart). Tela nova usa estes, sem
números nem cores soltos.

## Cantos

| O quê | Canto | No código |
| --- | --- | --- |
| Blocos: cartões, campos, gráfico, janelas | 12 | `Corner.box` |
| O que se toca: botões, chips, filtros | pílula | já vem do tema |
| Marcas: contagem de erros | 8 | `Corner.mark` |
| Marcas miúdas: quadradinho da cor, risquinhos | 4 | `Corner.tiny` |

## Espaços

`Gap.xs` 4, `Gap.s` 8, `Gap.m` 12, `Gap.l` 16, `Gap.xl` 24. A margem de toda tela é
`Gap.page` (16). Antes de um título de seção (`Heading`) vão 24, depois 8. Botão tem pelo menos
48 de altura.

## Letra

Roboto, a letra do Android, em dois pesos: normal e negrito (700).

| Uso | Tamanho |
| --- | --- |
| Título da tela | 20 |
| Título de seção e de linha | 17 |
| Texto e botões | 15 |
| Detalhe | 13 |
| Legenda (mínimo) | 12 |

Por que sem serifa: a revisão de J. T. E. Richardson, *The Legibility of Serif and Sans Serif
Typefaces* (Springer, 2022, [capítulo 15](https://link.springer.com/chapter/10.1007/978-3-030-90984-0_15)),
não encontrou diferença de legibilidade entre as duas em telas. O que ajuda a ler é tamanho e
contraste. A Roboto já vem com o Android e não aumenta o APK.

## Cores

Nas telas, use `context.colors` (segue o alto contraste), não as constantes. Um verde só para
texto e botão. `tipGreen` é só do "i" das dicas e `arrowGood` é só da seta no tabuleiro.

## Alto contraste

Vem desligado; liga em Configurações. Fundo preto, blocos contornados, o rei sai de trás do
texto e todo texto fica a 7:1 ou mais (nível AAA da WCAG). `test/visual_test.dart` confere os
contrastes das duas paletas.
