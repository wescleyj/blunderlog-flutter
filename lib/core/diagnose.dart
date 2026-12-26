/// Classificação feita só sobre o que o motor devolveu e ficou guardado no lance.
///
/// Mudou uma regra? Suba [rulesVersion]: os lances salvos são reclassificados na carga, sem
/// rodar o Stockfish de novo.
library;

import 'board.dart';
import 'classify.dart' as classify;

const rulesVersion = 4;

/// Pisos da análise (o que se mede), separados da régua (como se julga): abaixo de
/// [rawFloor] não se guarda linha; a partir de [teachFloor] se calcula a recomendação.
const rawFloor = 5.0, teachFloor = 10.0;

/// O dado bruto de um lance. `mate*` é do ponto de vista de quem jogou.
typedef Raw = ({
  String fen,
  String uci,
  String phase,
  double winBefore,
  double winAfter,
  double loss,
  int? mateBefore,
  int? mateAfter,
  double? shallowLoss,
  List<String> bestLine,
  List<String> replyLine,
});

typedef Diagnosis = ({String severity, String kind, Map<String, dynamic> detail});

const _obvious = {'hung_piece', 'ignored_threat', 'allowed_mate', 'lost_pawn'};

Diagnosis diagnose(Raw raw) {
  var level = classify.severity(raw.loss);
  final pos = fromFen(raw.fen);
  final played = parseUci(pos, raw.uci);
  if (level.isEmpty || played == null) {
    return (severity: '', kind: '', detail: const {});
  }
  final found = classify.kind(
    pos,
    played,
    best: raw.bestLine,
    reply: raw.replyLine,
    mateBefore: raw.mateBefore,
    mateAfter: raw.mateAfter,
    gamePhase: raw.phase,
  );
  if (level != 'inaccuracy') {
    final shortMate = found.name == 'missed_mate' && found.detail['mate_in'] <= 2;
    final deepOnly =
        !_obvious.contains(found.name) && (raw.shallowLoss ?? raw.loss) < classify.inaccuracy;
    // Só um cálculo longo enxerga, ou a partida continua ganha: anota, mas não vira lição.
    if (deepOnly || (raw.winAfter >= classify.stillWinning && !shortMate)) {
      level = 'inaccuracy';
    }
  }
  return (severity: level, kind: found.name, detail: found.detail);
}
