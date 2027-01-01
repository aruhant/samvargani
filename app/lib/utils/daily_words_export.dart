import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Temporary: recovers past daily words from the games saved on this device.
// To remove it, delete this file and its test, the isExportCode check in
// game_widget.dart, and crypto from pubspec.yaml.

// SHA-256 of the code. The code itself is not in source control.
const _exportCodeHash =
    'cf952e2374e3e760c34e7c178173a24e0dbae69dfe560ca82f96a8f88badda60';

bool isExportCode(String guess, {String hash = _exportCodeHash}) =>
    sha256.convert(utf8.encode(guess.trim().toLowerCase())).toString() == hash;

/// Every daily game saved on this device, oldest first. Read-only.
///
/// Games are recognised by their content because the storage key has changed
/// over time: first `game_<answer>`, now `game_<answer>_<day>_GameType.daily`.
List<Map<String, dynamic>> collectDailyWords(SharedPreferences prefs) {
  final words = <Map<String, dynamic>>[];
  for (final key in prefs.getKeys()) {
    final value = prefs.get(key);
    if (value is! String) continue;
    Object? game;
    try {
      game = jsonDecode(value);
    } on FormatException {
      continue; // a plain setting, such as the locale
    }
    if (game is! Map || game['answer'] is! Map) continue;
    if (game['gameType'] == 'practice' || game['gameType'] == 'tutorial') {
      continue;
    }
    words.add({'key': key, 'date': _dateFromKey(key), 'game': game});
  }
  // Undated words come first, because they are from the older key format.
  words.sort((a, b) => (a['date'] ?? '').compareTo(b['date'] ?? ''));
  return words;
}

String? _dateFromKey(String key) {
  final match = RegExp(r'_(\d+)_GameType\.daily$').firstMatch(key);
  if (match == null) return null;
  final day = int.parse(match.group(1)!);
  // For a few days in August 2025 this was the day of the month.
  if (day <= 31) return null;
  return DateTime.fromMillisecondsSinceEpoch(
    day * Duration.millisecondsPerDay,
    isUtc: true,
  ).toIso8601String().substring(0, 10);
}

/// Opens the system share sheet with the saved daily words as a JSON file.
/// Returns a message for the player.
Future<String> shareDailyWords(BuildContext context) async {
  try {
    final box = context.findRenderObject() as RenderBox?;
    final words = collectDailyWords(await SharedPreferences.getInstance());
    if (words.isEmpty) return 'No saved daily words';
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/samvargani_daily_words.json');
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(words));
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path, mimeType: 'application/json')],
      sharePositionOrigin:
          box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    ));
    return '${words.length} daily words';
  } catch (e) {
    return e.toString();
  }
}
