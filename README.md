# Blunderlog

App Android que mostra os erros de xadrez que você mais repete nas partidas do Chess.com e
como fugir deles. A análise é feita no próprio celular, com o Stockfish: não há conta, servidor
nem cadastro.

## Instalar

1. Abra [Releases](../../releases) no celular e baixe o arquivo `.apk` da versão mais nova.
2. Toque no arquivo e permita "instalar apps desta fonte" quando o Android pedir.
3. Abra o app e digite o seu usuário do Chess.com.

Precisa de um Android de 64 bits (os aparelhos dos últimos anos). A primeira análise demora:
deixe o app aberto e, se puder, o celular na tomada.

## Privacidade

O app só fala com a API pública do Chess.com, para baixar as partidas do usuário digitado.
As partidas e a análise ficam no armazenamento do app, fora do backup do Android.

## Desenvolver

Flutter 3.50. `flutter test` roda os testes; com `STOCKFISH=/caminho/do/stockfish` roda também
os que analisam partidas de verdade. Versões e assinatura: [docs/versoes.md](docs/versoes.md).

## Licença

[GPL-3.0](LICENSE). O app inclui o [Stockfish](https://stockfishchess.org) (pelo
[multistockfish](https://github.com/lichess-org/dart-multistockfish)) e as bibliotecas
[dartchess](https://github.com/lichess-org/dartchess) e
[chessground](https://github.com/lichess-org/flutter-chessground), todos GPL-3.0.

Não é afiliado ao Chess.com.
