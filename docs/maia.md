# Maia: que lance ensinar

Quando há mais de um lance bom numa posição em que você errou, o app precisa escolher qual
ensinar. Essa escolha é do **Maia-1**, uma rede neural treinada com partidas de pessoas para
prever o lance que alguém de um certo nível faria. O app vem com a rede 1100 e baixa a do seu
nível quando você quiser.

## O que ele faz e o que não faz

- **Faz:** entre os lances que o Stockfish aprovou (até 5 pontos de chance de vitória abaixo do
  melhor), ensina o que uma pessoa mais provavelmente faria.
- **Não faz:** não diz se um lance é erro (isso é só do Stockfish), não joga contra você e nunca
  recomenda um lance que o Stockfish reprovou.
- Vale para as partidas analisadas a partir da versão 1.4.0; as analisadas antes ficam como estavam.
- Trocar de nível muda as próximas análises; as partidas já analisadas ficam como estavam.

## Níveis

São nove redes, de 1100 a 1900, na escala de rating do Lichess.

- **Pelo seu rating:** o app pega a mediana das suas últimas 10 partidas (precisa de pelo menos
  5) e arredonda para baixo, de cem em cem, ficando entre 1100 e 1900.
- **Chess.com:** o rating é convertido para a escala do Lichess pela tabela de julho de 2026 do
  [ChessGoals](https://chessgoals.com/rating-comparison/) (blitz, bullet e rápida; partidas por
  correspondência não contam). É uma estimativa.
- **A pergunta:** quando o seu nível passa do que está em uso, o app pergunta uma vez se você quer
  a rede nova. Se o rating cair e voltar, ele não pergunta de novo. Ele nunca troca sozinho, nem
  sugere descer.
- **Configurações:** dá para escolher qualquer nível, para cima ou para baixo, a qualquer hora. A
  escolha é de cada conta.
- **Download:** cerca de 1,3 MB, uma vez por nível, direto do GitHub do projeto Maia. O arquivo só
  é usado se for idêntico ao publicado (SHA-256 fixado no app). Sem internet ou se algo der
  errado, continua valendo a rede que já estava, e a 1100 que vem no app nunca falta.

## Por que entrou

Medido com a rede 1100, em 30 partidas reais de um jogador iniciante, em 301 posições em que ele achou um lance
bom e havia mais de um: o Maia apontava o lance dele em 41%, o critério anterior (busca rasa
sem sacrifício) em 35% e o melhor lance do motor em 32%. É uma amostra de uma pessoa só. Os
outros níveis não foram medidos.

## Como roda

A rede tem 1,3 MB e é calculada em Dart (`lib/core/maia.dart`), em outro isolate, sem motor
extra. Ela só é carregada quando a primeira análise precisa, para o app abrir sem esperar por isso. Só é chamada nos lances com erro que têm mais de um bom lance. Os números conferem com os do
[Leela Chess Zero](https://lczero.org) (`test/maia_test.dart`).

## Origem e licença

`assets/maia-1100.pb.gz` é o arquivo `maia-1100.pb.gz` publicado em
[CSSLab/maia-chess](https://github.com/CSSLab/maia-chess) (versão 1.0), sem alteração, sob
[GPL-3.0](https://github.com/CSSLab/maia-chess/blob/master/LICENSE), a mesma licença do app.
As outras redes são os arquivos da mesma versão, baixados pelo app sob a mesma licença.
Autores: McIlroy-Young, Sen, Kleinberg e Anderson, *Aligning Superhuman AI with Human
Behavior: Chess as a Model System* ([KDD 2020](https://arxiv.org/abs/2006.01855)).
