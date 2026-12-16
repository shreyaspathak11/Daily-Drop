import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/config/env_config.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/button/primary_button.dart';
import 'package:daily_drop/data/providers/app_providers.dart';
import 'package:daily_drop/domain/entities/game_entity.dart';

Future<void> showCatchTheDropSheet(
  BuildContext context, {
  ValueChanged<String>? onJumpToDrop,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _CatchTheDropSheet(onJumpToDrop: onJumpToDrop),
  );
}

enum _GamePhase { intro, playing, feedback, summary }

class _CatchTheDropSheet extends ConsumerStatefulWidget {
  const _CatchTheDropSheet({this.onJumpToDrop});

  final ValueChanged<String>? onJumpToDrop;

  @override
  ConsumerState<_CatchTheDropSheet> createState() => _CatchTheDropSheetState();
}

class _CatchTheDropSheetState extends ConsumerState<_CatchTheDropSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fallController;

  bool _loading = true;
  String _editionDate = DropGameEngine.todayIstDate();
  List<GameRound> _rounds = const [];
  DailyGameStats _stats = const DailyGameStats();

  _GamePhase _phase = _GamePhase.intro;
  int _roundIdx = 0;
  List<bool> _results = [];
  bool _lastCorrect = false;
  String _lastAction = 'catch';
  GameRound? _lastRound;
  int _earnedXp = 0;

  @override
  void initState() {
    super.initState();
    _fallController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed &&
            _phase == _GamePhase.playing) {
          _submitAnswer('timeout');
        }
      });
    _loadGame();
  }

  @override
  void dispose() {
    _fallController.dispose();
    super.dispose();
  }

  Future<void> _loadGame() async {
    setState(() => _loading = true);
    try {
      final data = await ref.read(gameRepositoryProvider).fetchTodayGame();
      if (!mounted) return;
      setState(() {
        _editionDate = data.editionDate;
        _rounds = data.rounds;
        _stats = data.stats;
        if (data.stats.playedToday && data.stats.todayResults.isNotEmpty) {
          _results = List<bool>.from(data.stats.todayResults);
          _earnedXp = DropGameEngine.calculateRunXp(
            data.stats.todayScore ?? 0,
            data.rounds.length,
          );
          _phase = _GamePhase.summary;
        } else {
          _phase = _GamePhase.intro;
        }
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _startFreshRun() {
    MotionCurves.impactLight();
    setState(() {
      _roundIdx = 0;
      _results = [];
      _lastRound = null;
      _phase = _GamePhase.playing;
    });
    _fallController.forward(from: 0);
  }

  void _submitAnswer(String action) {
    _fallController.stop();
    if (_roundIdx >= _rounds.length) return;
    final round = _rounds[_roundIdx];
    final correct = action == 'timeout'
        ? false
        : action == 'catch'
            ? round.isReal
            : !round.isReal;

    if (correct) {
      MotionCurves.impactLight();
    } else {
      MotionCurves.tapTick();
    }

    setState(() {
      _results = [..._results, correct];
      _lastCorrect = correct;
      _lastAction = action;
      _lastRound = round;
      _phase = _GamePhase.feedback;
    });
  }

  Future<void> _advanceRound() async {
    MotionCurves.tapTick();
    final nextIdx = _roundIdx + 1;
    if (nextIdx >= _rounds.length) {
      final score = _results.where((ok) => ok).length;
      final total = _rounds.isEmpty ? _results.length : _rounds.length;
      final xp = DropGameEngine.calculateRunXp(score, total);
      setState(() {
        _earnedXp = xp;
        _phase = _GamePhase.summary;
      });
      final updatedStats = await ref.read(gameRepositoryProvider).saveRunScore(
            editionDate: _editionDate,
            score: score,
            totalRounds: total,
            results: _results,
          );
      if (mounted) setState(() => _stats = updatedStats);
    } else {
      setState(() {
        _roundIdx = nextIdx;
        _lastRound = null;
        _phase = _GamePhase.playing;
      });
      _fallController.forward(from: 0);
    }
  }

  Future<void> _shareScorecard() async {
    MotionCurves.tapTick();
    final score = _results.where((ok) => ok).length;
    final rankInfo = DropGameEngine.getRank(_stats.totalXp);
    final text = DropGameEngine.buildShareScorecard(
      editionDate: _editionDate,
      score: score,
      totalRounds: _rounds.isEmpty ? _results.length : _rounds.length,
      results: _results,
      streak: _stats.streak < 1 ? 1 : _stats.streak,
      rank: rankInfo.current,
      appUrl: EnvConfig.webAppUrl,
    );
    await Share.share(text, subject: 'Daily Drop — Catch the Drop');
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final rankInfo = DropGameEngine.getRank(_stats.totalXp);
    final correctSoFar = _results.where((ok) => ok).length;
    final fillRatio =
        _rounds.isEmpty ? 0.0 : (correctSoFar / _rounds.length).clamp(0.0, 1.0);

    return SafeArea(
      child: Container(
        margin: EdgeInsets.all(SizeConfig.r(10)),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(SizeConfig.r(28)),
          border: Border.all(color: palette.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Padding(
              padding: EdgeInsets.fromLTRB(
                SizeConfig.w(16),
                SizeConfig.h(14),
                SizeConfig.w(10),
                SizeConfig.h(10),
              ),
              child: Row(
                children: [
                  Container(
                    width: SizeConfig.r(38),
                    height: SizeConfig.r(38),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF38BDF8), Color(0xFF4F46E5)],
                      ),
                      borderRadius: BorderRadius.circular(SizeConfig.r(12)),
                    ),
                    child: Icon(
                      LucideIcons.droplets,
                      size: SizeConfig.r(20),
                      color: Colors.white,
                    ),
                  ),
                  SizeConfig.horizontalSpacer(2.6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Catch the Drop',
                          style: AppFonts.display(
                            size: SizeConfig.sp(15.5),
                            weight: FontWeight.w800,
                            color: palette.textPrimary,
                          ),
                        ),
                        Text(
                          '🔥 ${_stats.streak}d streak · ${rankInfo.current.emoji} ${rankInfo.current.name}',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: SizeConfig.sp(11.5),
                            fontWeight: FontWeight.w600,
                            color: palette.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(
                      LucideIcons.x,
                      size: SizeConfig.r(18),
                      color: palette.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: palette.border),

            // Body
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(SizeConfig.r(16)),
                child: _loading
                    ? Padding(
                        padding: EdgeInsets.symmetric(
                          vertical: SizeConfig.h(48),
                        ),
                        child: Column(
                          children: [
                            const CircularProgressIndicator(strokeWidth: 2.6),
                            SizeConfig.verticalSpacer(1.8),
                            Text(
                              'Distilling today\'s news droplets...',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: SizeConfig.sp(12),
                                color: palette.textMuted,
                              ),
                            ),
                          ],
                        ),
                      )
                    : _rounds.isEmpty
                        ? Padding(
                            padding: EdgeInsets.symmetric(
                              vertical: SizeConfig.h(36),
                            ),
                            child: Text(
                              'Today\'s droplets aren\'t ready yet. Check back after stories publish!',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: SizeConfig.sp(13),
                                color: palette.textSecondary,
                              ),
                            ),
                          )
                        : switch (_phase) {
                            _GamePhase.intro => _buildIntro(palette, rankInfo),
                            _GamePhase.playing =>
                              _buildPlaying(palette, fillRatio),
                            _GamePhase.feedback => _buildFeedback(palette),
                            _GamePhase.summary =>
                              _buildSummary(palette, rankInfo, correctSoFar),
                          },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRankLadder(AppPalette palette, DropRankProgress rankInfo) {
    return Container(
      padding: EdgeInsets.all(SizeConfig.r(13)),
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: BorderRadius.circular(SizeConfig.r(18)),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${rankInfo.current.emoji} ${rankInfo.current.name} (${_stats.totalXp} XP)',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(11.5),
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              Text(
                rankInfo.next != null
                    ? '${rankInfo.xpToNext} XP → ${rankInfo.next!.emoji} ${rankInfo.next!.name}'
                    : '🌊 Max Rank!',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(10.5),
                  fontWeight: FontWeight.w600,
                  color: palette.textMuted,
                ),
              ),
            ],
          ),
          SizeConfig.verticalSpacer(1.0),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: rankInfo.progress,
              minHeight: SizeConfig.h(7),
              backgroundColor: palette.border,
              valueColor: const AlwaysStoppedAnimation<Color>(
                Color(0xFF0EA5E9),
              ),
            ),
          ),
          SizeConfig.verticalSpacer(1.0),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: DropGameEngine.tiers.map((tier) {
              final active = tier.id == rankInfo.current.id;
              return Text(
                '${tier.emoji} ${tier.name}',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(9.5),
                  fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                  color: active ? palette.accent : palette.textMuted,
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildIntro(AppPalette palette, DropRankProgress rankInfo) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(SizeConfig.r(18)),
          decoration: BoxDecoration(
            color: palette.accentSoft,
            borderRadius: BorderRadius.circular(SizeConfig.r(22)),
            border: Border.all(color: palette.accentBorder),
          ),
          child: Column(
            children: [
              Text('💧', style: TextStyle(fontSize: SizeConfig.sp(34))),
              SizeConfig.verticalSpacer(0.8),
              Text(
                '60-Second News Arcade',
                style: AppFonts.display(
                  size: SizeConfig.sp(18),
                  weight: FontWeight.w800,
                  color: palette.textPrimary,
                ),
              ),
              SizeConfig.verticalSpacer(0.8),
              Text(
                '${_rounds.length} falling droplets from today\'s headlines — some are Real News, some are Clever Myths. Catch real drops into your glass & pop the fakes!',
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(12.5),
                  height: 1.5,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
        SizeConfig.verticalSpacer(1.6),
        _buildRankLadder(palette, rankInfo),
        SizeConfig.verticalSpacer(2.0),
        PrimaryButton(
          buttonText: 'Play Today\'s ${_rounds.length} Drops',
          useGradient: true,
          onPressed: _startFreshRun,
        ),
      ],
    );
  }

  Widget _buildPlaying(AppPalette palette, double fillRatio) {
    final round = _rounds[_roundIdx];
    final arenaHeight = SizeConfig.h(250);

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'DROP ${_roundIdx + 1} / ${_rounds.length}',
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(11),
                fontWeight: FontWeight.w700,
                color: palette.textMuted,
              ),
            ),
            Row(
              children: List.generate(_rounds.length, (i) {
                Color dotColor = palette.border;
                if (i < _results.length) {
                  dotColor = _results[i]
                      ? const Color(0xFF10B981)
                      : const Color(0xFFF43F5E);
                } else if (i == _roundIdx) {
                  dotColor = const Color(0xFF0EA5E9);
                }
                return Container(
                  margin: EdgeInsets.only(left: SizeConfig.w(4)),
                  width: SizeConfig.w(18),
                  height: SizeConfig.h(6),
                  decoration: BoxDecoration(
                    color: dotColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                );
              }),
            ),
          ],
        ),
        SizeConfig.verticalSpacer(1.2),

        // Falling Droplet Arena + Liquid Glass
        Container(
          height: arenaHeight,
          width: double.infinity,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: palette.isLight
                  ? const [Color(0xFFF0F9FF), Color(0xFFE0F2FE)]
                  : const [Color(0xFF0C1933), Color(0xFF081022)],
            ),
            borderRadius: BorderRadius.circular(SizeConfig.r(24)),
            border: Border.all(color: palette.accentBorder),
          ),
          child: AnimatedBuilder(
            animation: _fallController,
            builder: (context, _) {
              final progress = _fallController.value;
              final topOffset = 14.0 + progress * (arenaHeight * 0.42);

              return Stack(
                children: [
                  // Liquid Glass fill at bottom
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 420),
                      height: arenaHeight * (0.14 + fillRatio * 0.42),
                      width: double.infinity,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            const Color(0xFF2563EB).withValues(alpha: 0.48),
                            const Color(0xFF38BDF8).withValues(alpha: 0.24),
                          ],
                        ),
                        border: const Border(
                          top: BorderSide(color: Color(0xFF38BDF8), width: 1.5),
                        ),
                      ),
                    ),
                  ),

                  // Falling droplet card
                  Positioned(
                    top: topOffset,
                    left: SizeConfig.w(14),
                    right: SizeConfig.w(14),
                    child: Container(
                      padding: EdgeInsets.all(SizeConfig.r(14)),
                      decoration: BoxDecoration(
                        color: palette.surface.withValues(alpha: 0.96),
                        borderRadius: BorderRadius.circular(SizeConfig.r(22)),
                        border: Border.all(
                          color: const Color(0xFF38BDF8).withValues(alpha: 0.6),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color:
                                const Color(0xFF0EA5E9).withValues(alpha: 0.22),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: SizeConfig.w(8),
                              vertical: SizeConfig.h(3),
                            ),
                            decoration: BoxDecoration(
                              color: palette.accentSoft,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '💧 ${round.sourceTag}',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: SizeConfig.sp(10),
                                fontWeight: FontWeight.w800,
                                color: palette.accent,
                              ),
                            ),
                          ),
                          SizeConfig.verticalSpacer(0.8),
                          Text(
                            round.claim,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: SizeConfig.sp(13.5),
                              fontWeight: FontWeight.w700,
                              height: 1.35,
                              color: palette.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Top countdown bar
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: LinearProgressIndicator(
                      value: 1.0 - progress,
                      minHeight: 3.5,
                      backgroundColor: Colors.transparent,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFF38BDF8),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        SizeConfig.verticalSpacer(1.6),

        // Catch vs Pop arcade buttons
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () => _submitAnswer('catch'),
                child: Container(
                  padding: EdgeInsets.symmetric(vertical: SizeConfig.h(14)),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(SizeConfig.r(18)),
                    border: Border.all(
                      color: const Color(0xFF10B981).withValues(alpha: 0.5),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '💧 Catch (Real)',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(13.5),
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF10B981),
                    ),
                  ),
                ),
              ),
            ),
            SizeConfig.horizontalSpacer(2.6),
            Expanded(
              child: GestureDetector(
                onTap: () => _submitAnswer('pop'),
                child: Container(
                  padding: EdgeInsets.symmetric(vertical: SizeConfig.h(14)),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF43F5E).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(SizeConfig.r(18)),
                    border: Border.all(
                      color: const Color(0xFFF43F5E).withValues(alpha: 0.5),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '💨 Pop (Myth)',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(13.5),
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFFF43F5E),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFeedback(AppPalette palette) {
    final round = _lastRound;
    if (round == null) return const SizedBox.shrink();

    final color =
        _lastCorrect ? const Color(0xFF10B981) : const Color(0xFFF43F5E);
    final headline = _lastAction == 'timeout'
        ? 'Droplet slipped away!'
        : _lastCorrect
            ? (round.isReal
                ? '💧 Caught! Real News (+20 XP)'
                : '💨 Myth Busted! (+20 XP)')
            : (round.isReal
                ? 'Oops — that was actually Real!'
                : 'Gotcha — that was a Myth!');

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(SizeConfig.r(18)),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(SizeConfig.r(22)),
            border: Border.all(color: color.withValues(alpha: 0.45)),
          ),
          child: Column(
            children: [
              Icon(
                _lastCorrect
                    ? LucideIcons.checkCircle2
                    : LucideIcons.xCircle,
                size: SizeConfig.r(38),
                color: color,
              ),
              SizeConfig.verticalSpacer(1.0),
              Text(
                headline,
                textAlign: TextAlign.center,
                style: AppFonts.display(
                  size: SizeConfig.sp(16),
                  weight: FontWeight.w800,
                  color: palette.textPrimary,
                ),
              ),
              SizeConfig.verticalSpacer(0.8),
              Text(
                round.explanation,
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(12.5),
                  height: 1.5,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
        SizeConfig.verticalSpacer(2.0),
        PrimaryButton(
          buttonText: _roundIdx + 1 >= _rounds.length
              ? 'See My Daily Rank'
              : 'Next Drop →',
          useGradient: true,
          onPressed: _advanceRound,
        ),
      ],
    );
  }

  Widget _buildSummary(
    AppPalette palette,
    DropRankProgress rankInfo,
    int score,
  ) {
    final total = _rounds.isEmpty ? _results.length : _rounds.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(SizeConfig.r(16)),
          decoration: BoxDecoration(
            color: palette.accentSoft,
            borderRadius: BorderRadius.circular(SizeConfig.r(22)),
            border: Border.all(color: palette.accentBorder),
          ),
          child: Column(
            children: [
              Text(
                _results.map((ok) => ok ? '💧' : '❌').join(' '),
                style: TextStyle(fontSize: SizeConfig.sp(20)),
              ),
              SizeConfig.verticalSpacer(0.8),
              Text(
                '$score / $total Caught',
                style: AppFonts.display(
                  size: SizeConfig.sp(20),
                  weight: FontWeight.w800,
                  color: palette.textPrimary,
                ),
              ),
              SizeConfig.verticalSpacer(0.4),
              Text(
                '+$_earnedXp XP · 🔥 ${_stats.streak < 1 ? 1 : _stats.streak}-day streak · ${rankInfo.current.emoji} ${rankInfo.current.name}',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(12),
                  fontWeight: FontWeight.w700,
                  color: palette.accent,
                ),
              ),
              SizeConfig.verticalSpacer(1.4),
              Row(
                children: [
                  Expanded(
                    child: PrimaryButton(
                      buttonText: 'Share Scorecard',
                      useGradient: true,
                      onPressed: _shareScorecard,
                    ),
                  ),
                  SizeConfig.horizontalSpacer(2.2),
                  TextButton(
                    onPressed: _startFreshRun,
                    child: Text(
                      'Replay',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: SizeConfig.sp(12.5),
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        SizeConfig.verticalSpacer(1.4),
        _buildRankLadder(palette, rankInfo),
        SizeConfig.verticalSpacer(1.6),
        Text(
          'TODAY\'S STORIES BEHIND THE DROPS',
          style: GoogleFonts.plusJakartaSans(
            fontSize: SizeConfig.sp(10.5),
            fontWeight: FontWeight.w700,
            letterSpacing: 0.7,
            color: palette.textMuted,
          ),
        ),
        SizeConfig.verticalSpacer(0.8),
        for (var i = 0; i < _rounds.length; i++)
          Container(
            margin: EdgeInsets.only(bottom: SizeConfig.h(8)),
            padding: EdgeInsets.all(SizeConfig.r(12)),
            decoration: BoxDecoration(
              color: palette.background,
              borderRadius: BorderRadius.circular(SizeConfig.r(16)),
              border: Border.all(color: palette.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${(i < _results.length && _results[i]) ? '💧' : '❌'} [${_rounds[i].isReal ? 'REAL' : 'MYTH'}] ${_rounds[i].claim}',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: SizeConfig.sp(12),
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                      SizeConfig.verticalSpacer(0.4),
                      Text(
                        _rounds[i].explanation,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: SizeConfig.sp(11),
                          height: 1.4,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_rounds[i].dropId != null &&
                    widget.onJumpToDrop != null) ...[
                  SizeConfig.horizontalSpacer(2.0),
                  GestureDetector(
                    onTap: () {
                      Navigator.of(context).pop();
                      widget.onJumpToDrop!(_rounds[i].dropId!);
                    },
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: SizeConfig.w(10),
                        vertical: SizeConfig.h(5),
                      ),
                      decoration: BoxDecoration(
                        color: palette.accentSoft,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: palette.accentBorder),
                      ),
                      child: Text(
                        'Read',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: SizeConfig.sp(10.5),
                          fontWeight: FontWeight.w700,
                          color: palette.accent,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
