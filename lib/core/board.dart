/// Ajudas sobre a biblioteca de xadrez (dartchess) e descrição dos lances no idioma do app.
library;

import 'package:dartchess/dartchess.dart';

import 'l10n.dart';

const values = {Role.pawn: 1, Role.knight: 3, Role.bishop: 3, Role.rook: 5, Role.queen: 9};

/// Nome e gênero (true = feminino; em inglês não importa).
Map<String, (String, bool)> get names => english ? _namesEn : _namesPt;

const _namesEn = {
  'pawn': ('pawn', false),
  'knight': ('knight', false),
  'bishop': ('bishop', false),
  'rook': ('rook', false),
  'queen': ('queen', false),
  'king': ('king', false),
};

const _namesPt = {
  'pawn': ('peão', false),
  'knight': ('cavalo', false),
  'bishop': ('bispo', false),
  'rook': ('torre', true),
  'queen': ('dama', true),
  'king': ('rei', false),
};

Position fromFen(String fen) => Chess.fromSetup(Setup.parseFen(fen));

String roleName(Role role) => const {
  Role.pawn: 'pawn',
  Role.knight: 'knight',
  Role.bishop: 'bishop',
  Role.rook: 'rook',
  Role.queen: 'queen',
  Role.king: 'king',
}[role]!;

/// Lance legal a partir do UCI comum (roque como e1g1), no formato interno da biblioteca.
NormalMove? parseUci(Position pos, String uci) {
  final move = Move.parse(uci);
  if (move is! NormalMove) return null;
  final normal = pos.normalizeMove(move) as NormalMove;
  return pos.isLegal(normal) ? normal : null;
}

bool isCastling(Position pos, NormalMove move) =>
    pos.board.roleAt(move.from) == Role.king &&
    (pos.board.bySide(pos.turn).has(move.to) || (move.from.file - move.to.file).abs() == 2);

/// Casa de chegada como o jogador a vê (no roque, onde o rei para).
Square landing(Position pos, NormalMove move) {
  if (!isCastling(pos, move)) return move.to;
  final file = move.to.file > move.from.file ? File.g : File.c;
  return Square.fromCoords(file, move.from.rank);
}

/// O UCI comum (e1g1 no roque), que é o que se guarda.
String uciOf(Position pos, NormalMove move) =>
    NormalMove(from: move.from, to: landing(pos, move), promotion: move.promotion).uci;

bool isEnPassant(Position pos, NormalMove move) =>
    pos.board.roleAt(move.from) == Role.pawn &&
    move.from.file != move.to.file &&
    !pos.board.occupied.has(move.to);

bool isCapture(Position pos, NormalMove move) =>
    pos.board.bySide(pos.turn.opposite).has(move.to) || isEnPassant(pos, move);

Iterable<NormalMove> legalMoves(Position pos) sync* {
  for (final from in pos.board.bySide(pos.turn).squares) {
    final isPawn = pos.board.roleAt(from) == Role.pawn;
    for (final to in pos.legalMovesOf(from).squares) {
      if (isPawn && (to.rank == Rank.first || to.rank == Rank.eighth)) {
        for (final role in [Role.queen, Role.rook, Role.bishop, Role.knight]) {
          yield NormalMove(from: from, to: to, promotion: role);
        }
      } else {
        yield NormalMove(from: from, to: to);
      }
    }
  }
}

/// Notação do lance: as letras das peças em português ou em inglês.
String sanPt(Position pos, NormalMove move) {
  final san = pos.makeSan(move).$2;
  if (english || san.startsWith('O-O')) return san;
  return san.replaceAllMapped(
    RegExp('[NRQK]'),
    (m) => const {'N': 'C', 'R': 'T', 'Q': 'D', 'K': 'R'}[m[0]]!,
  );
}

/// noun('queen', 'seu') -> 'sua dama'; noun('queen', 'o') -> 'a dama'.
String noun(String piece, [String article = '']) {
  final (name, feminine) = names[piece]!;
  final word = english
      ? const {'seu': 'your', 'o': 'the', 'do': 'of the'}[article] ?? article
      : feminine
      ? const {'seu': 'sua', 'o': 'a', 'do': 'da'}[article] ?? article
      : article;
  return '$word $name'.trim();
}

/// 'cavalo captura em e5 (Cxe5)', 'dama para h5 com xeque (Dh5+)'.
String describe(Position pos, NormalMove move) {
  final san = sanPt(pos, move);
  if (isCastling(pos, move)) {
    final short = move.to.file > move.from.file;
    return tr(
      'roque ${short ? 'pequeno' : 'grande'} ($san)',
      '${short ? 'short' : 'long'} castling ($san)',
    );
  }
  final piece = names[roleName(pos.board.roleAt(move.from)!)]!.$1;
  final verb = isCapture(pos, move) ? tr('captura em', 'takes on') : tr('para', 'to');
  var suffix = '';
  if (move.promotion != null) {
    final to = names[roleName(move.promotion!)]!.$1;
    suffix += tr(', promovendo a $to', ', promoting to a $to');
  }
  final after = pos.playUnchecked(move);
  if (after.isCheckmate) {
    suffix += tr(' com xeque-mate', ' with checkmate');
  } else if (after.isCheck) {
    suffix += tr(' com xeque', ' with check');
  }
  return '$piece $verb ${move.to.name}$suffix ($san)';
}

/// A sequência em notação, parando no primeiro lance que não couber na posição.
String linePt(Position pos, List<String> line, [int limit = 5]) {
  final parts = <String>[];
  for (final uci in line.take(limit)) {
    final move = parseUci(pos, uci);
    if (move == null) break;
    parts.add(sanPt(pos, move));
    pos = pos.playUnchecked(move);
  }
  return parts.join(' ');
}

String seconds(double value) {
  final total = value.round();
  if (total < 60) return '$total s';
  final minutes = total ~/ 60, rest = total % 60;
  if (minutes < 60) return rest > 0 ? '$minutes min $rest s' : '$minutes min';
  final hours = minutes ~/ 60, m = minutes % 60;
  return m > 0 ? '$hours h $m min' : '$hours h';
}
