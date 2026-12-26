# O que o Blunderlog faz

A ideia: em vez de mostrar a análise de uma partida e esquecer, o app junta os erros de muitas
partidas suas, aponta os que mais se repetem e ajuda a treiná-los. Tudo é calculado no celular.

## Importação e análise

- Você informa o usuário do Chess.com, do Lichess ou os dois. O app baixa as partidas públicas (até
  200 de cada site) e, ao abrir, busca as novas. Se um site falhar, o outro segue.
- Do Lichess entram as partidas de xadrez padrão entre pessoas: variantes, partidas contra o
  computador do site, anuladas e PGN colado ficam de fora.
- O Stockfish roda no aparelho. Só as **30 partidas mais recentes** são analisadas, somando os dois
  sites por data (podem ser 15 e 15, ou todas de um). Em Configurações dá para mudar para 50, 60, 70
  ou 100. As antigas entram quando você pede (no fim da aba Partidas ou dentro da partida). O que já
  foi analisado continua contando se você diminuir o número.
- As 3 últimas ganham uma segunda passada, mais funda.
- Partidas com menos de 5 lances de cada lado são puladas.

## O que conta como erro

A medida é a queda na sua chance de vitória, com a mesma régua do Lichess:

| Nome | Queda |
|---|---|
| Imprecisão | 5 a 9 pontos |
| Erro | 10 a 14 pontos |
| Erro grave | 15 pontos ou mais |

O nome da abertura vem do Chess.com ou do Lichess, menos o do Sistema Londres, que o app reconhece
pelos lances: d4 e Bf4 entre os quatro primeiros das brancas, sem c4, e4 nem captura com o peão d
antes do bispo. Os sites o chamam de vários nomes ("Abertura do Peão da Dama", "Abertura Índia").

Só erro e erro grave viram lição. Duas quedas ficam anotadas como imprecisão: a que só um cálculo
muito longo enxerga (peça pendurada, ameaça ignorada, peão entregue e mate permitido contam mesmo
assim) e a que deixa a partida ainda ganha, com 85% ou mais (perder um mate em 1 ou 2 conta mesmo
assim).

A chance de vitória vem da avaliação do Stockfish pela curva do Lichess. A partida é dividida em
abertura (até o lance 10, com mais de 10 peças), final (até 6 peças além de reis e peões) e
meio-jogo (o resto). Entre os lances quase tão bons quanto o melhor, o app ensina o que não depende
de sacrifício nem de cálculo longo, e mostra no máximo 5 meios-lances de linha.

Cada erro recebe um tipo, decidido por regras sobre o tabuleiro e a linha do Stockfish: peça
pendurada, ameaça ignorada, peão entregue, peão de graça ignorado, material de graça ignorado,
ataque duplo sofrido, tática sofrida, tática perdida, mate permitido, mate perdido, rei
enfraquecido, abertura mal conduzida, final mal conduzido e lance sem plano (este último aparece
na partida, mas não entra nos pontos fracos).

O lance ensinado no lugar do seu é sempre um que o Stockfish aprova. Quando há mais de um, a rede
[Maia](maia.md) escolhe o que uma pessoa do nível escolhido mais provavelmente faria. Ela não
decide o que é erro. Havendo mate em até 5 lances, o lance ensinado é um que dá mate. O app vem
com o nível 1100; quando o seu rating chega a um nível acima, ele pergunta se você quer baixar essa
rede (1,3 MB), e em **Configurações** dá para escolher de 1100 a 1900.

## O que pesa mais

A ordem segue o seu momento, não o total da história: erros recentes pesam mais; um erro que você
parou de cometer perde peso até sair da lista; um erro já superado que volta passa a pesar em
dobro e aparece marcado como **Retrocedeu**.

## As abas

**Visual.** Tema escuro em tons de verde. O rei do ícone é o mascote do app: aparece grande e
apagado atrás das Lições e das perguntas dos Flashcards, espia do canto no começo dos Flashcards e
nas Configurações, e reage perto do tabuleiro, sem texto. Um rei por tela, parado e sem receber
toque.

| Expressão | Quando |
|---|---|
| Surpreso | Um tipo de erro que ainda não tinha acontecido |
| Desconfiado | Um erro que se repete, ou um flashcard errado |
| Meio bravo | Um erro que você já tinha corrigido e voltou |
| Contente | Erro do oponente aproveitado, ou flashcard certo |
| Radiante | Três acertos seguidos, ou sessão sem erros |
| Esperando | Análise em andamento, nada para mostrar ainda, ou "Não sei" |
| Impaciente | Erro do oponente que passou, ou falha ao buscar partidas |

**Sequência de dias e widget.** Rever 1 erro por dia mantém a sequência; a meta (3 a 20) é
escolhida por você. O widget da tela inicial mostra o rei, que muda de humor conforme o dia passa
sem treino. Regras completas em [rei.md](rei.md).

**Lições.** Pontos fracos e posições em que você já errou mais de uma vez, com filtro por cor e por
parte da partida (abertura, meio-jogo, final). "Como evitar" abre a dica (o que não fazer, o que fazer e
a pergunta para se fazer durante o jogo) sobre os exemplos no tabuleiro, com os botões Antes, Seu
lance, Castigo e Melhor. A dica fica no "i" no alto, num verde mais vivo para ser notado. "Treinar" abre os flashcards daquele erro.

**Flashcards.** Posições das suas partidas em sessões de até 10. Você joga o lance no tabuleiro e o
Stockfish confere: está certo se perder menos de 5 pontos de chance de vitória, mesmo não sendo o
primeiro lance do motor. Se o seu lance for bom, a explicação é sobre ele e o melhor só aparece se
você pedir. Se for errado, mostra o porquê. A revisão é espaçada (algoritmo FSRS, o do Anki).

**Padrões.** No alto, o que mais custa hoje (o mesmo primeiro lugar das Lições), com "Treinar". Abaixo,
um bloco para cada coisa que vai mal (fase, peça pendurada, pressa, relógio, aberturas, brancas ou
pretas, partidas ganhas que escaparam, como você perde) e a evolução por mês. O que vai bem, ou ainda
não tem partidas suficientes, fica numa linha no fim. Toque em qualquer um para ver os números.
Os blocos contam só as partidas recentes (30, ou quantas você escolheu); a evolução usa todo o
histórico. Relógio e Pressa olham o ritmo que você mais joga e dizem quanto tempo sobra quando você
perde, quanto você usa e quanto pensou antes dos erros graves.

**Última.** A partida mais recente, em um gráfico da sua chance de vencer. As linhas tracejadas
separam abertura, meio-jogo e final. Todos os seus erros ganham um
círculo vermelho; os maiores erros do oponente completam até cinco pontos, em losango amarelo, com a
informação se você aproveitou.
Toque num ponto, ou em qualquer lugar da curva, e o tabuleiro vai àquele lance; nos seus erros dá
para ver a posição, o seu lance, o castigo e o que era melhor. Abre na sua pior virada. A mesma
tela aparece ao abrir uma partida em **Partidas**. No alto, ao lado do nome do adversário, um botão
desconsidera a partida (dá para desfazer). Embaixo, **Para a próxima** abre a lição da partida.

**Partidas.** O histórico, com a contagem de erros e filtro por cor. O botão na linha desconsidera
uma partida (por exemplo, a que você abandonou por uma emergência); dá para desfazer.

## Tutorial

Na primeira abertura depois de a conta entrar (inclusive para quem atualizou o app), o rei mostra
o app em 5 passos curtos, com toque de verdade: abrir uma lição, rever a dica no "i", jogar um
flashcard de um lance, conhecer o menu e escolher a meta do dia. Os exemplos são inventados e não
entram nas suas estatísticas nem na sequência.

"Pular tutorial" está em todos os passos; quem pula fica com a meta de 3 por dia. Dá para rever em
Configurações. O código está em `lib/ui/tutorial.dart`.

## Configurações e atualização

- Idioma: inglês ou português, com a escolha também na primeira tela. Ver [idiomas.md](idiomas.md).
- Contas do Chess.com e do Lichess: trocar ou deixar em branco (as partidas de cada conta ficam
  separadas).
- Quantas partidas analisar: 30, 50, 60, 70 ou 100.
- Alto contraste (vem desligado): fundo preto, texto a 7:1 ou mais, blocos contornados e sem o
  rei atrás do texto.
- Modo econômico: o motor usa menos núcleos, esquenta menos e demora mais.
- Atualização: o app avisa quando há versão nova e abre o APK no navegador. Quem instala é o
  Android; o app não pede permissão para instalar nada.

## Privacidade

A única permissão é internet, usada com o Chess.com, o Lichess e o GitHub. Partidas e análises ficam no
aparelho e não entram no backup do Android. Detalhes em [seguranca.md](seguranca.md).
