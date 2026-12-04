import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/animations/drop_loader.dart';
import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/models/drop_model.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/data/drops_repository.dart';

class ActivityScreen extends ConsumerStatefulWidget {
  const ActivityScreen({super.key});

  @override
  ConsumerState<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends ConsumerState<ActivityScreen> {
  List<ActivityItem> _events = const [];
  int _activeToday = 0;
  int _memberCount = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final (events, active, total) =
          await ref.read(dropsRepositoryProvider).fetchActivityFeed();
      if (mounted) {
        setState(() {
          _events = events;
          _activeToday = active;
          _memberCount = total;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () =>
                        context.canPop() ? context.pop() : context.go('/'),
                    icon: Icon(
                      LucideIcons.arrowLeft,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Community Activity',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: _load,
                    icon: Icon(
                      LucideIcons.refreshCw,
                      size: 16,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),

            // Live pulse banner
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 2, 18, 12),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 13,
                ),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: palette.border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: DailyDropColors.signalGreen,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '$_activeToday active in the last 24h · $_memberCount community members',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            Expanded(
              child: _loading
                  ? const Center(
                      child: DropLoader(
                        compact: true,
                        label: 'Loading community pulse...',
                      ),
                    )
                  : _events.isEmpty
                      ? Center(
                          child: Text(
                            'No recent activity yet. React to a Short to kick things off!',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13.5,
                              color: palette.textMuted,
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                            itemCount: _events.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final item = _events[index];
                              return GestureDetector(
                                onTap: () {
                                  MotionCurves.tapTick();
                                  context.push('/drop/${item.dropId}');
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: palette.surface,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: palette.border),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 36,
                                        height: 36,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: palette.accentSoft,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: item.type == 'reaction'
                                            ? Text(
                                                item.emoji ?? '🔥',
                                                style: const TextStyle(
                                                  fontSize: 17,
                                                ),
                                              )
                                            : Icon(
                                                LucideIcons.messageSquare,
                                                size: 16,
                                                color: palette.accent,
                                              ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    item.actorName,
                                                    style: GoogleFonts
                                                        .spaceGrotesk(
                                                      fontSize: 13.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color:
                                                          palette.textPrimary,
                                                    ),
                                                  ),
                                                ),
                                                Text(
                                                  item.relativeTime,
                                                  style:
                                                      GoogleFonts.plusJakartaSans(
                                                    fontSize: 10.5,
                                                    color: palette.textMuted,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              item.detail,
                                              maxLines: 3,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.plusJakartaSans(
                                                fontSize: 13,
                                                height: 1.4,
                                                color: palette.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

