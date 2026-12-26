# Blunderlog

**Um app de Android que mostra os erros que você mais repete no xadrez e como fugir deles.**

Você digita o seu usuário do Chess.com, do Lichess ou dos dois; o app baixa as suas partidas e analisa as
30 mais recentes no próprio celular. Não precisa de cadastro, senha nem de computador.

<p>
  <img src="docs/imagens/0-entrada.png" width="200" alt="Tela para digitar o usuário">
  <img src="docs/imagens/1-licoes.png" width="200" alt="Lista dos seus pontos fracos">
  <img src="docs/imagens/5-ultima-partida.png" width="200" alt="Análise da última partida">
  <img src="docs/imagens/6-flashcards.png" width="200" alt="Flashcard com uma posição para jogar">
  <img src="docs/imagens/8-padroes.png" width="200" alt="Padrões: como você joga">
</p>

*As imagens usam partidas de exemplo.*

## Como instalar (passo a passo)

Faça tudo pelo celular. Funciona em Android 7 ou mais novo, de 64 bits (quase todos os
aparelhos dos últimos anos). Não existe versão para iPhone.

1. Toque aqui: **[abrir a página de versões](../../releases)**.
2. Na versão do alto da lista, procure a parte chamada **Assets** e toque no arquivo que termina em **`.apk`**
   (por exemplo, `blunderlog-1.8.1.apk`). Os outros arquivos não interessam.
3. Se o navegador avisar que o arquivo pode ser perigoso, toque em **Baixar mesmo assim**. O
   aviso aparece para qualquer app que não vem da Play Store.
4. Quando o download terminar, toque em **Abrir** (ou abra o arquivo na pasta *Downloads*).
5. Na primeira vez, o Android pede para **permitir instalar apps desta fonte**. Toque em
   **Configurações**, ligue a chave e volte.
6. Toque em **Instalar** e depois em **Abrir**.

## Primeiro uso

1. Digite o seu usuário do Chess.com, do Lichess ou dos dois (o nome que aparece no perfil) e toque em
   **Importar partidas**.
2. Espere. O celular analisa uma partida de cada vez, começando pela mais recente. A primeira
   vez pode demorar bastante: deixe o app aberto e, de preferência, o celular na tomada.
3. Já dá para usar enquanto ele analisa.

O app fala inglês e português. A primeira tela pergunta qual, com a bandeira; dá para trocar
depois em Configurações (Language · Idioma).

Na primeira vez, o rei apresenta o app em alguns passos para você tocar e experimentar. Pode
pular quando quiser e rever depois em Configurações.

## O que tem no app

| Aba | Para que serve |
|---|---|
| **Lições** | Os seus pontos fracos, do que mais pesa hoje ao que menos pesa, e como evitar cada um. |
| **Flashcards** | Posições das suas partidas para você jogar o lance certo, com revisão espaçada. |
| **Padrões** | Como você joga: fase, peças, relógio, aberturas, partidas ganhas e evolução. |
| **Última** | A partida mais recente num gráfico: toque onde a chance virou e veja o lance no tabuleiro. |
| **Partidas** | Todas as partidas, com a contagem de erros de cada uma. |

O lance que o app ensina é sempre aprovado pelo Stockfish. Quando há mais de um, a rede
[Maia](docs/maia.md) escolhe o que uma pessoa do seu nível mais provavelmente faria. Quando o seu
rating sobe de faixa, o app pergunta se você quer a rede do nível novo.

## O rei e a sequência de dias

**Rever 1 erro por dia mantém a sequência**: um flashcard respondido (certo ou errado) ou um erro
seu aberto na curva de uma partida. Você escolhe a meta do dia (3, 5, 10, 15 ou 20) no tutorial da
primeira abertura, e pode mudar em Configurações. O widget do rei mostra a sequência: ele fica contente quando
ela está salva, radiante quando você bate a meta, e vai se irritando quando o dia passa sem
treino (14h, 20h e 23h; a troca pode atrasar alguns minutos, para poupar bateria). Em verde, ele
lembra a pergunta do seu ponto fraco. Ele também se veste para a manhã, a madrugada, 30 dias
seguidos e datas como Carnaval, Páscoa e Natal. Há pelo menos uma roupa por mês.

Para colocar: **Configurações → Adicionar à tela inicial**, ou segure um espaço vazio da tela
inicial, toque em **Widgets** e procure **Blunderlog**.

Nos tabuleiros, use os botões para ver a posição, o seu lance, a resposta do adversário e o que
era melhor.

Explicação completa: [O que o Blunderlog faz](docs/funcionalidades.md). Novidades de cada versão:
[releases](../../releases).

## Atualizar ou trocar de conta

Quando sai uma versão nova, o app avisa ao abrir: toque em **Atualizar** para baixar o APK pelo
navegador e depois no arquivo baixado.

Toque na engrenagem no alto da tela.

<img src="docs/imagens/7-configuracoes.png" width="200" alt="Tela de configurações">

- **Procurar atualização**: se houver versão nova, o botão abre o download no seu navegador.
  Toque no arquivo baixado para instalar por cima; as suas análises continuam. O app não
  instala nada sozinho.
- **Alto contraste**: fundo preto, letras mais claras e blocos contornados. Vem desligado.
- **Modo econômico**: a análise esquenta menos o celular e demora mais.
- **Suas contas**: troque o usuário do Chess.com ou do Lichess, ou deixe em branco o site que não usa.
  As partidas de cada conta ficam guardadas separadas.
- **Quantas partidas analisar**: 30 (padrão), 50, 60, 70 ou 100, contando as mais recentes dos dois sites
  juntos. Quanto mais partidas, mais demora e mais o celular esquenta.

## Perguntas comuns

**É seguro?** O código é este aqui, aberto. O app pede apenas acesso à internet.

**Para onde vão os meus dados?** Para lugar nenhum. O app só conversa com o Chess.com e o Lichess (para
baixar as partidas, que são públicas) e com o GitHub (quando você procura atualização ou baixa a rede
Maia de outro nível). A
análise fica no celular e não entra no backup do Android.

**Gasta muita bateria?** Durante a análise, sim: o celular está calculando. Depois, quase nada.

**Uma partida que acabei de jogar não apareceu.** O site às vezes demora para publicar.
Toque no botão de atualizar no alto da tela um pouco depois.

---

## Para quem programa

App em Flutter 3.50. Como se comporta por dentro e o que foi testado: [docs/seguranca.md](docs/seguranca.md). O Stockfish roda no aparelho pelo
[multistockfish](https://github.com/lichess-org/dart-multistockfish).

| Pasta | Conteúdo |
|---|---|
| `lib/core` | importação, análise, classificação dos erros e prioridade (sem telas) |
| `lib/ui` | telas |
| `test` | testes |

```bash
flutter pub get
flutter test                                    # sem motor, pula a análise real
STOCKFISH=/caminho/do/stockfish flutter test    # tudo
flutter build apk --release --target-platform android-arm64
```

A compilação baixa a rede neural do Stockfish de `tests.stockfishchess.org`; a da Maia já vem
no repositório, em `assets/`. Publicação de versões e
assinatura: [docs/versoes.md](docs/versoes.md).
Sequência, widget do rei e convite: [docs/rei.md](docs/rei.md).
Cantos, espaços, letra e cores das telas: [docs/visual.md](docs/visual.md).

## Licença

[GPL-3.0](LICENSE). O app inclui o [Stockfish](https://stockfishchess.org) e as bibliotecas
[dartchess](https://github.com/lichess-org/dartchess) e
[chessground](https://github.com/lichess-org/flutter-chessground), todos GPL-3.0, além da rede
[Maia-1 1100](https://github.com/CSSLab/maia-chess) (GPL-3.0; ver [docs/maia.md](docs/maia.md)).

Não é afiliado ao Chess.com nem ao Lichess.
