/// O aviso de versão nova que aparece ao abrir o app.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../core/l10n.dart';
import '../core/update.dart';
import 'king.dart';
import 'theme.dart';
import 'widgets.dart';

/// A versão mais nova que a instalada, se a pessoa ainda não disse "Depois" para ela.
/// [skipped] guarda essa versão. Sem internet, ou com o GitHub fora do ar, não é nada.
Future<Release?> pendingUpdate(File skipped, [Future<Release?> Function()? find]) async {
  try {
    final release =
        await (find ?? () async => newerRelease((await PackageInfo.fromPlatform()).version))();
    if (release == null) return null;
    if (await skipped.exists() && await skipped.readAsString() == release.version) return null;
    return release;
  } catch (_) {
    return null;
  }
}

Future<void> offerUpdate(BuildContext context, Release release, File skipped) async {
  final update = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: Row(
        children: [
          const KingFace(Mood.radiant, height: 56),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              tr('Versão ${release.version} disponível', 'Version ${release.version} is available'),
            ),
          ),
        ],
      ),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in release.notes) Text('• $line'),
          const SizedBox(height: Gap.m),
          Note(installHint),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(tr('Depois', 'Later')),
        ),
        // Na linha dos botões, só a largura do texto.
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: () => Navigator.pop(context, true),
          child: Text(tr('Atualizar', 'Update')),
        ),
      ],
    ),
  );
  if (update == true) {
    if (context.mounted) await openOutside(context, release.download);
  } else if (update == false) {
    // Tocar fora só fecha: o aviso volta na próxima vez.
    await skipped.writeAsString(release.version);
  }
}
