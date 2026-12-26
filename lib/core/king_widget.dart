/// A ponte com o widget nativo. Fora do Android (e nos testes) não faz nada.
library;

import 'dart:convert';

import 'package:flutter/services.dart';

import 'streak.dart';

const kingChannel = MethodChannel('blunderlog/rei');

Future<T?> _call<T>(String method, [Object? argument]) async {
  try {
    return await kingChannel.invokeMethod<T>(method, argument);
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}

Future<void> publishKing(Streak streak) =>
    _call('update', jsonEncode(streak.timeline(DateTime.now())));

/// A tela inicial aceita fixar e ainda não há rei nela.
Future<bool> canInvite() async => await _call<bool>('canPin') ?? false;

Future<void> pinKing() => _call('pin');

/// O app foi aberto por um toque no widget.
Future<bool> openedFromKing() async => await _call<bool>('takeLaunch') ?? false;
