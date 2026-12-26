# Segurança e resistência do app

## O que o app pode fazer no celular

- Uma única permissão: internet. Nada de armazenamento, câmera, contatos ou instalar apps.
- Fala só com `api.chess.com` e `lichess.org` (partidas, somente leitura, sem chave) e `api.github.com` (versão nova),
  por HTTPS.
- A rede Maia de outro nível, só quando a pessoa pede, vem do release do projeto Maia em
  `github.com` (que redireciona para `githubusercontent.com`). Só é usada se o SHA-256 for o fixado
  no app e passar de 3 MB é recusado; o nome do arquivo não vem da rede.
- Não instala nada sozinho: a atualização abre no navegador, e só um APK dos releases deste
  repositório.
- Sem cópia de segurança do Android (`allowBackup="false"`) e sem componentes abertos a outros apps
  além da tela inicial. O widget não é exportado e os toques nele usam `PendingIntent` imutável.
- O que vem dos sites é tratado como não confiável: tamanho do PGN limitado (e o da resposta do
  Lichess), nome de arquivo derivado por resumo. Links do Chess.com só valem se forem dele; o do Lichess é montado
  pelo app a partir do identificador conferido.

## Releases

- A chave de assinatura nunca entra no repositório: vem dos segredos do GitHub, usados só no push
  para a `main`.
- O Flutter baixado no CI tem o sha256 conferido.

## Como tentamos quebrar

- `test/quebra_test.dart` e `test/quebra_telas_test.dart`: toques repetidos, sair no meio, tela
  deitada, fila de análise.
- `test/macaco_test.dart`: toques, arrastos, voltar, sair do app e virar a tela ao acaso, com rede
  falhando. Para rodar mais: `MACACO_SEMENTES=40 flutter test test/macaco_test.dart`.

## Não verificado

- Os testes automáticos rodam no computador, não num aparelho Android nem em emulador.
  Notificações do sistema, economia de bateria e o Android encerrando o app ficam por conta do uso.
- O Stockfish do celular (biblioteca `multistockfish`) não é exercitado pelos testes.
- As dependências não passaram por uma base de vulnerabilidades (o ambiente de testes não a alcança).
