import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:daily_drop/core/animations/drop_loader.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';
import 'package:daily_drop/domain/entities/preferences_entity.dart';

void main() {
  test('DropItem.cleanBullets strips mechanical prefixes cleanly', () {
    final drop = DropItem(
      id: 'drop-1',
      title: 'Next-gen open-weights reasoning model launches',
      url: 'https://example.com/model',
      source: 'anthropic',
      tags: const ['AI', 'MODELS'],
      summaryBullets: const [
        'What happened: New model released with 2x speed.',
        'Results: Beats prior benchmarks by 14%.',
        'Why it matters: Runs cleanly on consumer GPUs.',
      ],
      viewCount: 42,
      createdAt: DateTime.now().toUtc(),
      reactions: const [],
      commentCount: 3,
    );

    expect(drop.cleanBullets, [
      'New model released with 2x speed.',
      'Beats prior benchmarks by 14%.',
      'Runs cleanly on consumer GPUs.',
    ]);
    expect(drop.sourceLabel, 'ANTHROPIC');
    expect(drop.domain, 'example.com');
  });

  test('UserPreferences defaults to Ceramic Light mode', () {
    const prefs = UserPreferences();
    expect(prefs.theme, AppThemeMode.light);
    expect(prefs.audioSpeed, 1.0);
  });

  testWidgets('DropLoader renders label cleanly', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(AppThemeMode.light),
        home: const Scaffold(
          body: DropLoader(label: 'Dropping latest stories...'),
        ),
      ),
    );

    expect(find.text('Dropping latest stories...'), findsOneWidget);
  });
}
