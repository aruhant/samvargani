import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paheli/utils/daily_words_export.dart';
import 'package:shared_preferences/shared_preferences.dart';

String game(String answer, String type, {String? title}) => jsonEncode({
      'answer': {'answer': answer, 'meaning': 'अर्थ', 'title': title},
      'lines': [],
      'gameType': type,
    });

void main() {
  test('collects daily words from every key format and changes nothing',
      () async {
    final stored = <String, Object>{
      'uid': 'private-id',
      'name': '{"answer": "not a game"}',
      'locale': 'hi_IN',
      'runCount': 12,
      'darkMode': false,
      'game_मेघ_0_GameType.practice': game('मेघ', 'practice'),
      'game_समय': game('समय', 'tutorial'),
      'game_नदी_20454_GameType.daily': game('नदी', 'daily'),
      'game_सागर_20320_GameType.daily': game('सागर', 'daily'),
      'game_वन_17_GameType.daily': game('वन', 'daily'),
      'game_दावत': game('दावत', 'daily', title: '21 सितम्बर'),
      'पुराना': game('पुराना', 'daily'),
    };
    SharedPreferences.setMockInitialValues(stored);
    final prefs = await SharedPreferences.getInstance();

    final words = collectDailyWords(prefs);

    final dates = {
      for (final w in words) w['game']['answer']['answer']: w['date'],
    };
    expect(dates, {
      'वन': null,
      'दावत': null,
      'पुराना': null,
      'सागर': '2025-08-20',
      'नदी': '2026-01-01',
    });
    expect(words.map((w) => w['date']).skip(3), ['2025-08-20', '2026-01-01']);
    expect(
      words.firstWhere((w) => w['key'] == 'game_दावत')['game'],
      jsonDecode(stored['game_दावत'] as String),
    );
    expect({for (final k in prefs.getKeys()) k: prefs.get(k)}, stored);
  });

  test('accepts only the export code', () {
    final hash = sha256.convert(utf8.encode('export-test')).toString();
    expect(isExportCode(' Export-Test ', hash: hash), isTrue);
    expect(isExportCode('export', hash: hash), isFalse);
    expect(isExportCode('', hash: hash), isFalse);
  });
}
