/// Nome da família da abertura, em português quando há um nome consagrado.
library;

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
