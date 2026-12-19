import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/domain/entities/game_entity.dart';

/// Compact Play More (Storm Rush +10 XP) & Daily Quests (+5 XP) card on the Victory screen.
class DailyQuestsCard extends StatelessWidget {
  const DailyQuestsCard({
    super.key,
    required this.completedQuests,
    required this.readsToday,
    required this.canPlayRush,
    required this.onStartStormRush,
    required this.onShareScore,
  });

  final List<String> completedQuests;
  final int readsToday;
  final bool canPlayRush;
  final VoidCallback onStartStormRush;
  final VoidCallback onShareScore;

  @override
  Widget build(BuildContext context) {
    final isLight = context.palette.isLight;
    final rushBestXp = DailyQuestIds.extractStormRushBestXp(completedQuests);
    final rushDone = rushBestXp >= DailyQuestIds.maxStormRushXp;
    final readDone = completedQuests.contains(DailyQuestIds.read2);
    final shareDone = completedQuests.contains(DailyQuestIds.shareScore);

    final earnedBonus = DailyQuestIds.bonusXpFor(completedQuests);
    final subColor = isLight
        ? const Color(0xFF64748B)
        : Colors.white.withValues(alpha: 0.65);

    Color rowBg(bool isDone) {
      if (isDone) {
        return isLight
            ? const Color(0xFFECFDF5)
            : const Color(0xFF10B981).withValues(alpha: 0.12);
      }
      return isLight
          ? const Color(0xFFF0F9FF)
          : Colors.white.withValues(alpha: 0.05);
    }

    Color rowBorder(bool isDone) {
      if (isDone) {
        return isLight
            ? const Color(0xFFA7F3D0)
            : const Color(0xFF34D399).withValues(alpha: 0.30);
      }
      return isLight
          ? const Color(0xFFBAE6FD)
          : Colors.white.withValues(alpha: 0.10);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '⚡ Play More & Daily Quests',
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(12.2),
                fontWeight: FontWeight.w800,
                color: isLight ? const Color(0xFF0F172A) : Colors.white,
              ),
            ),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: SizeConfig.w(8),
                vertical: SizeConfig.h(2.5),
              ),
              decoration: BoxDecoration(
                color: earnedBonus >= DailyQuestIds.maxDailyBonusXp
                    ? (isLight
                        ? const Color(0xFFD1FAE5)
                        : const Color(0xFF10B981).withValues(alpha: 0.22))
                    : (isLight
                        ? const Color(0xFFE0F2FE)
                        : const Color(0xFF0EA5E9).withValues(alpha: 0.22)),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '+$earnedBonus / ${DailyQuestIds.maxDailyBonusXp} XP',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(9.8),
                  fontWeight: FontWeight.w900,
                  color: earnedBonus >= DailyQuestIds.maxDailyBonusXp
                      ? (isLight
                          ? const Color(0xFF047857)
                          : const Color(0xFF6EE7B7))
                      : (isLight
                          ? const Color(0xFF0369A1)
                          : const Color(0xFF7DD3FC)),
                ),
              ),
            ),
          ],
        ),
        SizeConfig.verticalSpacer(0.9),

        // Quest 1: Storm Rush (+10 XP)
        Container(
          padding: EdgeInsets.all(SizeConfig.r(10)),
          decoration: BoxDecoration(
            color: rowBg(rushDone),
            borderRadius: BorderRadius.circular(SizeConfig.r(16)),
            border: Border.all(color: rowBorder(rushDone)),
          ),
          child: Row(
            children: [
              Container(
                width: SizeConfig.r(34),
                height: SizeConfig.r(34),
                decoration: BoxDecoration(
                  color: rushDone
                      ? const Color(0xFF10B981).withValues(alpha: 0.18)
                      : const Color(0xFFF59E0B)
                          .withValues(alpha: isLight ? 0.16 : 0.22),
                  borderRadius: BorderRadius.circular(SizeConfig.r(11)),
                ),
                child: Icon(
                  rushDone ? LucideIcons.checkCircle2 : LucideIcons.zap,
                  size: SizeConfig.r(17),
                  color: rushDone
                      ? const Color(0xFF10B981)
                      : (isLight
                          ? const Color(0xFFD97706)
                          : const Color(0xFFFDE68A)),
                ),
              ),
              SizedBox(width: SizeConfig.w(9)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Storm Rush · 10 Fast Drops',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: SizeConfig.sp(11.8),
                        fontWeight: FontWeight.w800,
                        color:
                            isLight ? const Color(0xFF0F172A) : Colors.white,
                      ),
                    ),
                    Text(
                      rushDone
                          ? '+${DailyQuestIds.maxStormRushXp}/${DailyQuestIds.maxStormRushXp} XP maxed today · Replay anytime!'
                          : rushBestXp > 0
                              ? '+$rushBestXp/${DailyQuestIds.maxStormRushXp} XP earned · Beat your score for more!'
                              : '3 hearts ❤️❤️❤️ · 1 XP per correct drop (up to +10 XP)',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: SizeConfig.sp(10),
                        color: subColor,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: SizeConfig.w(6)),
              GestureDetector(
                onTap: canPlayRush ? onStartStormRush : null,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: SizeConfig.w(11),
                    vertical: SizeConfig.h(6),
                  ),
                  decoration: BoxDecoration(
                    gradient: rushDone
                        ? null
                        : const LinearGradient(
                            colors: [
                              Color(0xFFFBBF24),
                              Color(0xFFFB923C),
                              Color(0xFFFB7185),
                            ],
                          ),
                    color: rushDone
                        ? (isLight
                            ? Colors.white
                            : const Color(0xFF10B981).withValues(alpha: 0.18))
                        : null,
                    borderRadius: BorderRadius.circular(999),
                    border: rushDone
                        ? Border.all(
                            color: const Color(0xFF34D399)
                                .withValues(alpha: 0.45),
                          )
                        : null,
                  ),
                  child: Text(
                    rushDone
                        ? 'Replay'
                        : rushBestXp > 0
                            ? '$rushBestXp/10 · Go'
                            : 'Up to +10 XP',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(10.5),
                      fontWeight: FontWeight.w900,
                      color: rushDone
                          ? (isLight
                              ? const Color(0xFF047857)
                              : const Color(0xFF6EE7B7))
                          : const Color(0xFF04121F),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        SizeConfig.verticalSpacer(0.7),

        // Quest 2: Read 2 Headlines (+3 XP)
        Container(
          padding: EdgeInsets.all(SizeConfig.r(9.5)),
          decoration: BoxDecoration(
            color: rowBg(readDone),
            borderRadius: BorderRadius.circular(SizeConfig.r(15)),
            border: Border.all(color: rowBorder(readDone)),
          ),
          child: Row(
            children: [
              Container(
                width: SizeConfig.r(31),
                height: SizeConfig.r(31),
                decoration: BoxDecoration(
                  color: readDone
                      ? const Color(0xFF10B981).withValues(alpha: 0.18)
                      : const Color(0xFF0EA5E9)
                          .withValues(alpha: isLight ? 0.14 : 0.22),
                  borderRadius: BorderRadius.circular(SizeConfig.r(10)),
                ),
                child: Icon(
                  readDone ? LucideIcons.checkCircle2 : LucideIcons.bookOpen,
                  size: SizeConfig.r(15),
                  color: readDone
                      ? const Color(0xFF10B981)
                      : (isLight
                          ? const Color(0xFF0284C7)
                          : const Color(0xFF7DD3FC)),
                ),
              ),
              SizedBox(width: SizeConfig.w(9)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Read 2 Headlines (${readsToday.clamp(0, 2)}/2)',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: SizeConfig.sp(11.4),
                        fontWeight: FontWeight.w700,
                        color:
                            isLight ? const Color(0xFF0F172A) : Colors.white,
                      ),
                    ),
                    Text(
                      'Tap Read on stories below',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: SizeConfig.sp(9.6),
                        color: subColor,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: SizeConfig.w(9),
                  vertical: SizeConfig.h(4),
                ),
                decoration: BoxDecoration(
                  color: readDone
                      ? (isLight
                          ? const Color(0xFFD1FAE5)
                          : const Color(0xFF10B981).withValues(alpha: 0.22))
                      : (isLight
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.10)),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  readDone ? 'Done' : '+3 XP',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: SizeConfig.sp(10),
                    fontWeight: FontWeight.w900,
                    color: readDone
                        ? (isLight
                            ? const Color(0xFF047857)
                            : const Color(0xFF6EE7B7))
                        : (isLight
                            ? const Color(0xFF0369A1)
                            : const Color(0xFFBAE6FD)),
                  ),
                ),
              ),
            ],
          ),
        ),
        SizeConfig.verticalSpacer(0.7),

        // Quest 3: Share Scorecard (+2 XP)
        Container(
          padding: EdgeInsets.all(SizeConfig.r(9.5)),
          decoration: BoxDecoration(
            color: rowBg(shareDone),
            borderRadius: BorderRadius.circular(SizeConfig.r(15)),
            border: Border.all(color: rowBorder(shareDone)),
          ),
          child: Row(
            children: [
              Container(
                width: SizeConfig.r(31),
                height: SizeConfig.r(31),
                decoration: BoxDecoration(
                  color: shareDone
                      ? const Color(0xFF10B981).withValues(alpha: 0.18)
                      : const Color(0xFF8B5CF6)
                          .withValues(alpha: isLight ? 0.14 : 0.22),
                  borderRadius: BorderRadius.circular(SizeConfig.r(10)),
                ),
                child: Icon(
                  shareDone ? LucideIcons.checkCircle2 : LucideIcons.share2,
                  size: SizeConfig.r(15),
                  color: shareDone
                      ? const Color(0xFF10B981)
                      : (isLight
                          ? const Color(0xFF7C3AED)
                          : const Color(0xFFC4B5FD)),
                ),
              ),
              SizedBox(width: SizeConfig.w(9)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Share Your Scorecard',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: SizeConfig.sp(11.4),
                        fontWeight: FontWeight.w700,
                        color:
                            isLight ? const Color(0xFF0F172A) : Colors.white,
                      ),
                    ),
                    Text(
                      'Challenge a friend to beat your score',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: SizeConfig.sp(9.6),
                        color: subColor,
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: shareDone ? null : onShareScore,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: SizeConfig.w(9),
                    vertical: SizeConfig.h(4),
                  ),
                  decoration: BoxDecoration(
                    color: shareDone
                        ? (isLight
                            ? const Color(0xFFD1FAE5)
                            : const Color(0xFF10B981).withValues(alpha: 0.22))
                        : (isLight
                            ? const Color(0xFF7C3AED)
                            : const Color(0xFF8B5CF6).withValues(alpha: 0.35)),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    shareDone ? 'Done' : '+2 XP',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(10),
                      fontWeight: FontWeight.w900,
                      color: shareDone
                          ? (isLight
                              ? const Color(0xFF047857)
                              : const Color(0xFF6EE7B7))
                          : Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
