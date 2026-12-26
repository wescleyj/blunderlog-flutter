# Maia: que lance ensinar

Quando há mais de um lance bom numa posição em que você errou, o app precisa escolher qual
ensinar. Essa escolha é do **Maia-1 1100**, uma rede neural treinada com partidas de pessoas
para prever o lance que alguém faria.

## O que ele faz e o que não faz

- **Faz:** entre os lances que o Stockfish aprovou (até 5 pontos de chance de vitória abaixo do
  melhor), ensina o que uma pessoa mais provavelmente faria.
- **Não faz:** não diz se um lance é erro (isso é só do Stockfish), não joga contra você e nunca
  recomenda um lance que o Stockfish reprovou.
- Vale para as partidas analisadas a partir da versão 1.4.0; as analisadas antes ficam como estavam.
- O "1100" é o menor nível entre os modelos Maia-1, na escala de rating do Lichess.

## Por que entrou

Medido em 30 partidas reais de um jogador iniciante, em 301 posições em que ele achou um lance
bom e havia mais de um: o Maia apontava o lance dele em 41%, o critério anterior (busca rasa
sem sacrifício) em 35% e o melhor lance do motor em 32%. É uma amostra de uma pessoa só.

## Como roda

A rede tem 1,3 MB e é calculada em Dart (`lib/core/maia.dart`), em outro isolate, sem motor
extra. Ela só é carregada quando a primeira análise precisa, para o app abrir sem esperar por isso. Só é chamada nos lances com erro que têm mais de um bom lance. Os números conferem com os do
[Leela Chess Zero](https://lczero.org) (`test/maia_test.dart`).

## Origem e licença

`assets/maia-1100.pb.gz` é o arquivo `maia-1100.pb.gz` publicado em
[CSSLab/maia-chess](https://github.com/CSSLab/maia-chess) (versão 1.0), sem alteração, sob
[GPL-3.0](https://github.com/CSSLab/maia-chess/blob/master/LICENSE), a mesma licença do app.
Autores: McIlroy-Young, Sen, Kleinberg e Anderson, *Aligning Superhuman AI with Human
Behavior: Chess as a Model System* ([KDD 2020](https://arxiv.org/abs/2006.01855)).
