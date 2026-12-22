import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:memory_grid/systems/game_recorder.dart';
import 'package:memory_grid/systems/level_system.dart';
import 'package:memory_grid/systems/points_system.dart';

void main() {
  // The database hides scores above the maximum it calculates itself. If this
  // fails, the rules changed: increase GameRecorder.rulesVersion and add a
  // migration, or honest scores will be treated as fake.
  test('Flawless scores match the answer key in the database migration', () {
    expect(GameRecorder.rulesVersion, 2);

    final sql = File('supabase/migrations/20261212000001_rules_v2.sql')
        .readAsStringSync();
    final keyBlock = sql.substring(
        sql.indexOf('select * from (values'), sql.indexOf(') as k (lvl'));
    final answerKey = {
      for (final match in RegExp(r'\((\d+), (\d+)\)').allMatches(keyBlock))
        int.parse(match[1]!): int.parse(match[2]!),
    };
    expect(answerKey, hasLength(19));

    final levelSystem = LevelSystem();
    final comboSystem = ComboSystem();
    final pointsSystem = PointsSystem();
    for (int level = 1; level <= 1000; level++) {
      for (int tile = 0; tile < levelSystem.getPatternSize(level); tile++) {
        comboSystem.increment();
        pointsSystem.addCorrectPlacement(comboSystem.multiplier);
      }
      final expected = answerKey[level];
      if (expected != null) {
        expect(pointsSystem.score, expected, reason: 'level $level');
      }
    }
  });
}
