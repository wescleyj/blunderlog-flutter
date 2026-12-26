/// O que cada tipo de erro é, o que não fazer e o que fazer no lugar.
library;

import 'l10n.dart';

class Lesson {
  const Lesson(this.kind, this.title, this.what, this.avoid, this.todo, this.question);
  final String kind, title, what, avoid;
  final List<String> todo;
  final String question; // a pergunta curta para fazer durante a partida
}

const _pt = [
  Lesson(
    'hung_piece',
    'Peça pendurada',
    'Você deixa uma peça onde o adversário pode capturá-la de graça, ou por uma que vale menos.',
    'Não solte a peça antes de olhar quem ataca a casa de destino e o que ficou sem defesa na casa de onde ela saiu.',
    [
      'Escolha o lance, mas ainda não jogue.',
      'Olhe a casa de destino: quem ataca e quem defende?',
      'Olhe o que a peça defendia antes de sair. Alguma coisa ficou solta?',
    ],
    'Se eu jogar isso, o que ele captura?',
  ),
  Lesson(
    'ignored_threat',
    'Ameaça ignorada',
    'O adversário já estava atacando uma peça sua e você jogou outra coisa.',
    'Não siga o seu plano antes de ver o que o último lance dele passou a atacar.',
    [
      'Depois de cada lance dele, pergunte o que ele ameaça capturar.',
      'Se uma peça sua está atacada, defenda, mova ou ganhe algo maior.',
      'Só então volte ao seu plano.',
    ],
    'O que o último lance dele ameaçou?',
  ),
  Lesson(
    'lost_pawn',
    'Peão entregue',
    'Você deixa um peão cair sem receber nada em troca.',
    'Não trate peão como sobra: conte quem ataca e quem defende antes de avançar ou abandonar.',
    [
      'Veja quais peões seus ele pode atacar depois do seu lance.',
      'Confira se cada um tem tantos defensores quanto atacantes.',
      'Se não tiver, defenda antes ou escolha outro lance.',
    ],
    'Algum peão meu fica sem defesa?',
  ),
  Lesson(
    'missed_pawn',
    'Peão de graça ignorado',
    'O adversário deixa um peão sem defesa suficiente e você joga outra coisa.',
    'Não passe direto por um peão solto para fazer um lance de desenvolvimento ou de espera.',
    [
      'Olhe todas as suas capturas, inclusive as de peão.',
      'Conte as trocas: quem fica com a última peça na casa?',
      'Se a captura é segura, ela costuma vir antes do plano.',
    ],
    'Tenho algum peão para ganhar de graça?',
  ),
  Lesson(
    'allowed_fork',
    'Ataque duplo sofrido',
    'Uma peça do adversário ataca duas suas ao mesmo tempo, e você só consegue salvar uma.',
    'Não deixe duas peças, ou o rei e uma peça, ao alcance de um mesmo salto de cavalo ou lance de dama.',
    [
      'Localize os cavalos e a dama do adversário antes de jogar.',
      'Veja em que casas eles chegam com xeque ou atacando algo sem defesa.',
      'Defenda uma das peças ou controle essa casa antes que ele chegue lá.',
    ],
    'Existe uma casa de onde ele ataca duas coisas?',
  ),
  Lesson(
    'allowed_tactic',
    'Tática sofrida',
    'Nada cai na hora, mas o adversário tem uma sequência de lances que ganha material.',
    'Não confie só no primeiro lance da resposta. O perigo costuma vir no segundo ou no terceiro.',
    [
      'Liste os xeques que ele tem depois do seu lance.',
      'Liste as capturas dele, mesmo as que parecem ruins.',
      'Siga cada uma até a posição se acalmar. Se perder material, escolha outro lance.',
    ],
    'Quais são os xeques e as capturas dele agora?',
  ),
  Lesson(
    'missed_capture',
    'Material de graça ignorado',
    'O adversário deixa uma peça desprotegida e você joga outra coisa.',
    'Não siga com o seu plano sem antes conferir o que o último lance dele deixou solto.',
    [
      'Depois de cada lance dele, pergunte o que deixou de ser defendido.',
      'Confira todas as suas capturas possíveis, uma por uma.',
      'Se a captura é segura, ela vem antes do plano.',
    ],
    'O que o último lance dele deixou sem defesa?',
  ),
  Lesson(
    'missed_tactic',
    'Tática perdida',
    'Você tinha uma sequência que ganhava material e escolheu um lance tranquilo.',
    'Não jogue o lance natural quando há peças soltas ou um rei exposto do outro lado.',
    [
      'Procure sinais: peça sem defesa, rei exposto, peças na mesma linha.',
      'Se achar um sinal, teste primeiro os seus xeques e as suas capturas.',
      'Calcule a sequência até o fim antes de começar.',
    ],
    'Tenho algum xeque ou captura que o obriga a responder?',
  ),
  Lesson(
    'allowed_mate',
    'Mate permitido',
    'Seu lance abre um mate forçado contra o seu rei.',
    'Não ataque do outro lado do tabuleiro enquanto o seu rei tem poucas casas de fuga e peças inimigas por perto.',
    [
      'Conte quantas casas de fuga o seu rei tem.',
      'Verifique todos os xeques do adversário, até os que entregam peça.',
      'Na dúvida, abra uma casa de fuga ou troque a peça que ataca.',
    ],
    'Que xeques ele tem, e para onde meu rei foge?',
  ),
  Lesson(
    'missed_mate',
    'Mate perdido',
    'Você tinha um mate forçado e deixou o adversário escapar.',
    'Não capture material por reflexo quando o rei inimigo está sem casas.',
    [
      'Quando o rei dele tiver poucas casas, pare e procure o mate.',
      'Teste todos os seus xeques, começando pelos que tiram mais casas dele.',
      'Só depois pense em ganhar material.',
    ],
    'O rei dele tem para onde fugir se eu der xeque?',
  ),
  Lesson(
    'king_safety',
    'Rei enfraquecido',
    'O seu lance abre caminho para o adversário atacar o seu rei.',
    'Não mova os peões da frente do rei nem tire os defensores dele sem um motivo concreto.',
    [
      'Antes de avançar o peão, veja que casas ele deixa de proteger.',
      'Conte as peças do adversário apontadas para o seu rei.',
      'Se não há ameaça real, melhore uma peça no lugar.',
    ],
    'Que xeques ele passa a ter contra o meu rei?',
  ),
  Lesson(
    'opening_principles',
    'Abertura mal conduzida',
    'Você perde vantagem nos primeiros lances sem perder material: tempo, centro ou desenvolvimento.',
    'Não mova a mesma peça duas vezes nem saia com a dama cedo sem ganhar algo com isso.',
    [
      'Ocupe ou dispute o centro com peões.',
      'Traga cavalos e bispos para o jogo antes da dama.',
      'Faça o roque antes de começar um ataque.',
    ],
    'Este lance traz uma peça nova para o jogo?',
  ),
  Lesson(
    'endgame_technique',
    'Final mal conduzido',
    'Com poucas peças no tabuleiro, um lance impreciso muda o resultado.',
    'Não jogue o final no automático nem deixe o rei parado na última fileira.',
    [
      'Leve o rei para o centro ou para perto dos peões.',
      'Procure criar um peão passado, ou parar o dele.',
      'Antes de cada lance de peão, conte a corrida até a promoção.',
    ],
    'Meu rei está ajudando?',
  ),
  Lesson(
    'positional',
    'Lance sem plano',
    'Nada é capturado, mas a posição piora: uma peça fica passiva ou o adversário ganha espaço.',
    'Não faça um lance só para passar a vez quando não sabe o que fazer.',
    [
      'Ache a sua peça que menos participa do jogo.',
      'Encontre uma casa melhor para ela e o caminho até lá.',
      'Antes de jogar, pergunte o que o adversário quer fazer.',
    ],
    'Qual é a minha pior peça?',
  ),
];

const _en = [
  Lesson(
    'hung_piece',
    'Hanging piece',
    'You leave a piece where your opponent can take it for free, or with something worth less.',
    'Don\'t let go of the piece before checking who attacks the square it lands on and what you left undefended behind.',
    [
      'Pick your move, but don\'t play it yet.',
      'Look at the landing square: who attacks it and who defends it?',
      'Look at what the piece was defending. Is anything loose now?',
    ],
    'If I play this, what can they take?',
  ),
  Lesson(
    'ignored_threat',
    'Ignored threat',
    'Your opponent was already attacking one of your pieces and you played something else.',
    'Don\'t carry on with your plan before seeing what their last move started attacking.',
    [
      'After each of their moves, ask what they threaten to take.',
      'If a piece is attacked, defend it, move it or win something bigger.',
      'Only then go back to your plan.',
    ],
    'What did their last move threaten?',
  ),
  Lesson(
    'lost_pawn',
    'Pawn given away',
    'You let a pawn fall and get nothing back.',
    'Don\'t treat pawns as spares: count attackers and defenders before pushing or leaving one.',
    [
      'See which of your pawns they can attack after your move.',
      'Check that each one has as many defenders as attackers.',
      'If not, defend it first or pick another move.',
    ],
    'Is any pawn of mine left undefended?',
  ),
  Lesson(
    'missed_pawn',
    'Free pawn missed',
    'Your opponent leaves a pawn poorly defended and you play something else.',
    'Don\'t walk past a loose pawn to make a developing or waiting move.',
    [
      'Look at all your captures, pawn captures too.',
      'Count the trades: who has the last piece on the square?',
      'If the capture is safe, it usually comes before the plan.',
    ],
    'Is there a free pawn I can take?',
  ),
  Lesson(
    'allowed_fork',
    'Forked',
    'One enemy piece attacks two of yours at once, and you can only save one.',
    'Don\'t leave two pieces, or your king and a piece, within reach of the same knight jump or queen move.',
    [
      'Find their knights and queen before you move.',
      'See which squares they can reach with check or hitting something undefended.',
      'Defend one of the pieces or control that square before they get there.',
    ],
    'Is there a square from which they hit two things?',
  ),
  Lesson(
    'allowed_tactic',
    'Fell for a tactic',
    'Nothing falls right away, but your opponent has a sequence that wins material.',
    'Don\'t trust only the first move of the reply. The danger usually comes on the second or third.',
    [
      'List the checks they have after your move.',
      'List their captures, even the ones that look bad.',
      'Follow each one until the position calms down. If you lose material, pick another move.',
    ],
    'What checks and captures do they have now?',
  ),
  Lesson(
    'missed_capture',
    'Free material missed',
    'Your opponent leaves a piece unprotected and you play something else.',
    'Don\'t carry on with your plan without checking what their last move left loose.',
    [
      'After each of their moves, ask what stopped being defended.',
      'Check all your possible captures, one by one.',
      'If the capture is safe, it comes before the plan.',
    ],
    'What did their last move leave undefended?',
  ),
  Lesson(
    'missed_tactic',
    'Missed tactic',
    'You had a sequence that won material and chose a quiet move.',
    'Don\'t play the natural move when there are loose pieces or an exposed king on the other side.',
    [
      'Look for signs: undefended piece, exposed king, pieces on the same line.',
      'If you find one, try your checks and captures first.',
      'Calculate the sequence to the end before you start it.',
    ],
    'Do I have a check or capture that forces a reply?',
  ),
  Lesson(
    'allowed_mate',
    'Mate allowed',
    'Your move opens a forced mate against your king.',
    'Don\'t attack on the other side while your king has few escape squares and enemy pieces nearby.',
    [
      'Count how many escape squares your king has.',
      'Check all their checks, even the ones that give up a piece.',
      'When in doubt, make an escape square or trade off the attacker.',
    ],
    'What checks do they have, and where does my king go?',
  ),
  Lesson(
    'missed_mate',
    'Missed mate',
    'You had a forced mate and let your opponent off the hook.',
    'Don\'t grab material by reflex when the enemy king has no squares.',
    [
      'When their king has few squares, stop and look for mate.',
      'Try all your checks, starting with the ones that take away the most squares.',
      'Only then think about winning material.',
    ],
    'Where can their king run if I check?',
  ),
  Lesson(
    'king_safety',
    'King weakened',
    'Your move opens the way for your opponent to attack your king.',
    'Don\'t move the pawns in front of your king or pull away its defenders without a concrete reason.',
    [
      'Before pushing the pawn, see which squares it stops protecting.',
      'Count their pieces aimed at your king.',
      'If there is no real threat, improve a piece instead.',
    ],
    'What new checks do they get against my king?',
  ),
  Lesson(
    'opening_principles',
    'Poor opening play',
    'You lose your edge in the first moves without losing material: time, center or development.',
    'Don\'t move the same piece twice or bring the queen out early without gaining something.',
    [
      'Take or contest the center with pawns.',
      'Bring knights and bishops out before the queen.',
      'Castle before starting an attack.',
    ],
    'Does this move bring a new piece into the game?',
  ),
  Lesson(
    'endgame_technique',
    'Endgame slip',
    'With few pieces on the board, one sloppy move changes the result.',
    'Don\'t play the endgame on autopilot or leave your king sitting on the back rank.',
    [
      'Bring your king to the center or close to the pawns.',
      'Try to create a passed pawn, or stop theirs.',
      'Before each pawn move, count the race to promotion.',
    ],
    'Is my king helping?',
  ),
  Lesson(
    'positional',
    'Aimless move',
    'Nothing is captured, but your position gets worse: a piece turns passive or your opponent gains space.',
    'Don\'t make a move just to pass the turn when you don\'t know what to do.',
    [
      'Find your least active piece.',
      'Find a better square for it and the way there.',
      'Before moving, ask what your opponent wants to do.',
    ],
    'Which is my worst piece?',
  ),
];

final _byKindPt = {for (final l in _pt) l.kind: l};
final _byKindEn = {for (final l in _en) l.kind: l};

/// A lição de cada tipo de erro, no idioma do app.
Map<String, Lesson> get lessons => english ? _byKindEn : _byKindPt;
