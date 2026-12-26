/// O que cada tipo de erro é, o que não fazer e o que fazer no lugar.
library;

class Lesson {
  const Lesson(this.kind, this.title, this.what, this.avoid, this.todo, this.question);
  final String kind, title, what, avoid;
  final List<String> todo;
  final String question; // a pergunta curta para fazer durante a partida
}

const _lessons = [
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

final Map<String, Lesson> lessons = {for (final l in _lessons) l.kind: l};
