/// Nome da família da abertura. Fica guardado em português quando há um nome consagrado (é o que
/// junta partidas na mesma abertura) e volta ao inglês só na hora de mostrar.
library;

import 'package:dartchess/dartchess.dart';

import 'l10n.dart';
import 'pgn.dart' show maxPgnChars;

const _pt = {
  'Sicilian Defense': 'Defesa Siciliana',
  'French Defense': 'Defesa Francesa',
  'Caro Kann Defense': 'Defesa Caro-Kann',
  'Scandinavian Defense': 'Defesa Escandinava',
  'Pirc Defense': 'Defesa Pirc',
  'Modern Defense': 'Defesa Moderna',
  'Alekhines Defense': 'Defesa Alekhine',
  'Philidor Defense': 'Defesa Philidor',
  'Petrovs Defense': 'Defesa Petrov',
  'Kings Indian Defense': 'Defesa Índia do Rei',
  'Queens Indian Defense': 'Defesa Índia da Dama',
  'Nimzo Indian Defense': 'Defesa Nimzoíndia',
  'Slav Defense': 'Defesa Eslava',
  'Semi Slav Defense': 'Defesa Semieslava',
  'Dutch Defense': 'Defesa Holandesa',
  'Grunfeld Defense': 'Defesa Grünfeld',
  'Benoni Defense': 'Defesa Benoni',
  'Italian Game': 'Abertura Italiana',
  'Giuoco Piano Game': 'Giuoco Piano',
  'Two Knights Defense': 'Defesa dos Dois Cavalos',
  'Ruy Lopez Opening': 'Ruy López',
  'Scotch Game': 'Abertura Escocesa',
  'Vienna Game': 'Abertura Vienense',
  'Four Knights Game': 'Abertura dos Quatro Cavalos',
  'Three Knights Opening': 'Abertura dos Três Cavalos',
  'Bishops Opening': 'Abertura do Bispo',
  'Center Game': 'Abertura do Centro',
  'Ponziani Opening': 'Abertura Ponziani',
  'Kings Gambit': 'Gambito do Rei',
  'Queens Gambit': 'Gambito da Dama',
  'London System': 'Sistema Londres',
  'English Opening': 'Abertura Inglesa',
  'Reti Opening': 'Abertura Réti',
  'Birds Opening': 'Abertura Bird',
  'Catalan Opening': 'Abertura Catalã',
  'Queens Pawn Opening': 'Abertura do Peão da Dama',
  'Kings Pawn Opening': 'Abertura do Peão do Rei',
  'Kings Knight Opening': 'Abertura do Cavalo do Rei',
  'Nimzowitsch Larsen Attack': 'Ataque Nimzowitsch-Larsen',
  'Nimzowitsch Defense': 'Defesa Nimzowitsch',
  'Trompowsky Attack': 'Ataque Trompowsky',
  'Van t Kruijs Opening': 'Abertura Van \'t Kruijs',
  // Nomes que só o Lichess usa para as mesmas aberturas.
  'Ruy Lopez': 'Ruy López',
  'Petrov Defense': 'Defesa Petrov',
  'Russian Game': 'Defesa Petrov',
  'Alekhine Defense': 'Defesa Alekhine',
  'Queens Pawn Game': 'Abertura do Peão da Dama',
  'Kings Pawn Game': 'Abertura do Peão do Rei',
  'Van t Kruijs': 'Abertura Van \'t Kruijs',
};

final _familyEnd = RegExp(r'^(.*?\b(?:Defense|Opening|Game|Gambit|Attack|System|Formation)\b)');

/// '.../openings/Sicilian-Defense-Open-2...d6' -> 'Defesa Siciliana'.
String familyFromUrl(String url) {
  if (!url.contains('/openings/')) return '';
  final slug = url.replaceAll(RegExp(r'/+$'), '').split('/').last;
  if (slug.isEmpty || slug == 'Undefined') return '';
  // Os lances começam em "-2.Nf3" ou "...3.d4": o nome acaba antes do primeiro número.
  final name = slug.split(RegExp(r'[-.]*\d')).first.replaceAll('-', ' ').trim();
  final family = _familyEnd.firstMatch(name)?[1] ?? name;
  return _pt[family] ?? family;
}

/// 'Caro-Kann Defense: Advance Variation' -> 'Defesa Caro-Kann': o nome do Lichess escrito como o
/// do Chess.com, para a mesma abertura contar junta.
String familyFromName(String name) {
  if (name.contains('London System')) return _pt['London System']!;
  var plain = name.split(RegExp('[:,]')).first;
  for (final (from, to) in const [('-', ' '), ("'s ", 's '), ("'", ' '), ('é', 'e'), ('ü', 'u')]) {
    plain = plain.replaceAll(from, to);
  }
  plain = plain.replaceAll(RegExp(' +'), ' ').trim();
  if (plain == '?') return '';
  final family = _familyEnd.firstMatch(plain)?[1] ?? plain;
  return _pt[family] ?? family;
}

/// Grafias que o nome em inglês pede e o endereço do site não traz.
const _spelling = {
  'Defesa Caro-Kann': 'Caro-Kann Defense',
  'Defesa Alekhine': "Alekhine's Defense",
  'Defesa Petrov': "Petrov's Defense",
  'Defesa Índia do Rei': "King's Indian Defense",
  'Defesa Índia da Dama': "Queen's Indian Defense",
  'Defesa Nimzoíndia': 'Nimzo-Indian Defense',
  'Defesa Semieslava': 'Semi-Slav Defense',
  'Ruy López': 'Ruy Lopez',
  'Abertura do Bispo': "Bishop's Opening",
  'Gambito do Rei': "King's Gambit",
  'Gambito da Dama': "Queen's Gambit",
  'Abertura do Peão da Dama': "Queen's Pawn Opening",
  'Abertura do Peão do Rei': "King's Pawn Opening",
  'Abertura do Cavalo do Rei': "King's Knight Opening",
  'Abertura Bird': "Bird's Opening",
  'Ataque Nimzowitsch-Larsen': 'Nimzowitsch-Larsen Attack',
  "Abertura Van 't Kruijs": "Van 't Kruijs Opening",
};

final _fromPt = () {
  final map = {..._spelling};
  for (final e in _pt.entries) {
    map.putIfAbsent(e.value, () => e.key);
  }
  return map;
}();

/// Famílias menos comuns, guardadas em inglês: traduzidas só na tela, para não separar partidas
/// já importadas das novas.
const _ptOnScreen = {
  'Closed Sicilian Defense': 'Defesa Siciliana Fechada',
  'Owens Defense': 'Defesa Owen',
  'Old Indian Defense': 'Defesa Índia Antiga',
  'Czech Defense': 'Defesa Tcheca',
  'St George Defense': 'Defesa St. George',
  'Englund Gambit': 'Gambito Englund',
  'Benko Gambit': 'Gambito Benko',
  'Budapest Gambit': 'Gambito Budapeste',
  'Danish Gambit': 'Gambito Dinamarquês',
  'Blackmar Diemer Gambit': 'Gambito Blackmar-Diemer',
  'Hungarian Opening': 'Abertura Húngara',
  'Polish Opening': 'Abertura Polonesa',
  'Grob Opening': 'Abertura Grob',
  'Van Geet Opening': 'Abertura Van Geet',
  'Mieses Opening': 'Abertura Mieses',
  'Saragossa Opening': 'Abertura Saragoça',
  'Anderssen Opening': 'Abertura Anderssen',
  'Kings Fianchetto Opening': 'Abertura do Fianqueto do Rei',
  'Indian Game': 'Abertura Índia',
  'Colle System': 'Sistema Colle',
  'Torre Attack': 'Ataque Torre',
  'Kings Indian Attack': 'Ataque Índio do Rei',
  'Richter Veresov Attack': 'Ataque Richter-Veresov',
};

/// O nome guardado, no idioma do app. O que não está em nenhuma lista fica como veio.
String openingName(String stored) =>
    english ? _fromPt[stored] ?? stored : _ptOnScreen[stored] ?? stored;

/// O nome que vale para a partida. Os sites chamam o Sistema Londres de vários nomes ("Abertura do
/// Peão da Dama", "Indian Game"...), então ele é reconhecido pelos lances; o resto fica como veio.
String openingFor(String named, String pgn) => _isLondon(pgn) ? _pt['London System']! : named;

/// d4 e Bf4 entre os quatro primeiros lances das brancas. Antes do bispo sair, c4 (Gambito da
/// Dama), e4 ou uma captura com o peão d (Englund, 1...c5) já levaram o jogo para outra abertura.
bool _isLondon(String pgn) {
  if (pgn.length > maxPgnChars) return false;
  try {
    final moves = PgnGame.parsePgn(pgn).moves.mainline().take(7).toList();
    var queenPawn = false;
    for (var i = 0; i < moves.length; i += 2) {
      final san = moves[i].san.replaceAll(RegExp(r'[+#!?]'), '');
      if (san == 'd4') {
        queenPawn = true;
      } else if (san == 'Bf4') {
        return queenPawn;
      } else if (san == 'c4' || san == 'e4' || san.startsWith('dx')) {
        return false;
      }
    }
  } catch (_) {
    return false;
  }
  return false;
}
