import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:daily_drop/core/animations/drop_loader.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/button/primary_button.dart';
import 'package:daily_drop/core/widgets/button/reaction_chip_button.dart';
import 'package:daily_drop/core/widgets/surface/surface_card.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';
import 'package:daily_drop/domain/entities/game_entity.dart';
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

  testWidgets('SizeConfig initializes and PrimaryButton inside SurfaceCard triggers tap',
      (WidgetTester tester) async {
    var tapped = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(AppThemeMode.light),
        builder: (context, child) {
          SizeConfig.init(context);
          return child ?? const SizedBox.shrink();
        },
        home: Scaffold(
          body: Center(
            child: SurfaceCard(
              padding: EdgeInsets.all(SizeConfig.r(16)),
              child: PrimaryButton(
                buttonText: 'Continue',
                useGradient: true,
                onPressed: () => tapped = true,
              ),
            ),
          ),
        ),
      ),
    );

    expect(SizeConfig.relativeWidth(10), greaterThan(0));
    expect(find.text('Continue'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    expect(tapped, isTrue);
  });

  test('Reaction strategy enforces mutually exclusive polarity and private dislike count',
      () {
    final initial = DropItem.defaultEmojis
        .map((e) => ReactionSummary(emoji: e, count: 0, reactedByMe: false))
        .toList();

    // Turning on 👍 and 💡 works together (both positive)
    final step1 = DropItem.applyOptimisticReactionToggle(initial, '👍');
    final step2 = DropItem.applyOptimisticReactionToggle(step1, '💡');
    expect(step2.firstWhere((r) => r.emoji == '👍').reactedByMe, isTrue);
    expect(step2.firstWhere((r) => r.emoji == '👍').count, 1);
    expect(step2.firstWhere((r) => r.emoji == '💡').reactedByMe, isTrue);
    expect(step2.firstWhere((r) => r.emoji == '💡').signalWeight, 1.5);

    // Turning on 👎 clears positive reactions and keeps public count at 0
    final step3 = DropItem.applyOptimisticReactionToggle(step2, '👎');
    expect(step3.firstWhere((r) => r.emoji == '👎').reactedByMe, isTrue);
    expect(step3.firstWhere((r) => r.emoji == '👎').count, 0);
    expect(step3.firstWhere((r) => r.emoji == '👍').reactedByMe, isFalse);
    expect(step3.firstWhere((r) => r.emoji == '👍').count, 0);
    expect(step3.firstWhere((r) => r.emoji == '💡').reactedByMe, isFalse);

    // Turning on ⚡ clears 👎
    final step4 = DropItem.applyOptimisticReactionToggle(step3, '⚡');
    expect(step4.firstWhere((r) => r.emoji == '⚡').reactedByMe, isTrue);
    expect(step4.firstWhere((r) => r.emoji == '👎').reactedByMe, isFalse);
  });

  testWidgets('ReactionChipButton animates on tap and hides count for dislike',
      (WidgetTester tester) async {
    var tappedEmoji = '';

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(AppThemeMode.light),
        builder: (context, child) {
          SizeConfig.init(context);
          return child ?? const SizedBox.shrink();
        },
        home: Scaffold(
          body: Row(
            children: [
              ReactionChipButton(
                reaction: const ReactionSummary(
                  emoji: '💡',
                  count: 4,
                  reactedByMe: false,
                ),
                showLabel: true,
                onTap: () => tappedEmoji = '💡',
              ),
              ReactionChipButton(
                reaction: const ReactionSummary(
                  emoji: '👎',
                  count: 9,
                  reactedByMe: false,
                ),
                showLabel: true,
                onTap: () => tappedEmoji = '👎',
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Insightful'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('9'), findsNothing);

    await tester.tap(find.text('💡'));
    await tester.pump(const Duration(milliseconds: 180));
    await tester.pumpAndSettle();
    expect(tappedEmoji, '💡');
  });

  test('DropGameEngine computes Dewdrop -> Rainmaker -> Cloudburst -> Tsunami ranks and streak',
      () {
    expect(DropGameEngine.getRank(0).current.name, 'Dewdrop');
    expect(DropGameEngine.getRank(250).current.name, 'Rainmaker');
    expect(DropGameEngine.getRank(700).current.name, 'Cloudburst');
    expect(DropGameEngine.getRank(1500).current.name, 'Tsunami');
    expect(DropGameEngine.calculateRunXp(6, 6), 175);
    expect(
      DropGameEngine.calculateStreak(
        ['2026-12-17', '2026-12-16', '2026-12-15', '2026-12-12'],
        '2026-12-17',
      ),
      3,
    );
  });
}
