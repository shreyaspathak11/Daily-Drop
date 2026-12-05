import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/animations/drop_loader.dart';
import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/constants/route_names.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/app_bar/primary_app_bar.dart';
import 'package:daily_drop/data/providers/app_providers.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';
import 'package:daily_drop/presentation/features/activity/widgets/activity_event_card.dart';
import 'package:daily_drop/presentation/features/activity/widgets/activity_pulse_banner.dart';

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
          await ref.read(communityRepositoryProvider).fetchActivityFeed();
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
            PrimaryAppBar(
              title: 'Community Activity',
              actions: [
                IconButton(
                  onPressed: _load,
                  icon: Icon(
                    LucideIcons.refreshCw,
                    size: SizeConfig.r(16),
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
            ActivityPulseBanner(
              activeToday: _activeToday,
              memberCount: _memberCount,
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
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: SizeConfig.relativeWidth(8.0),
                            ),
                            child: Text(
                              'No recent activity yet. React to a Short to kick things off!',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: SizeConfig.sp(13.5),
                                color: palette.textMuted,
                              ),
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            padding: EdgeInsets.fromLTRB(
                              SizeConfig.relativeWidth(4.8),
                              SizeConfig.relativeHeight(0.5),
                              SizeConfig.relativeWidth(4.8),
                              SizeConfig.relativeHeight(3.0),
                            ),
                            itemCount: _events.length,
                            separatorBuilder: (_, __) =>
                                SizeConfig.verticalSpacer(1.2),
                            itemBuilder: (context, index) {
                              final item = _events[index];
                              return ActivityEventCard(
                                item: item,
                                onTap: () {
                                  MotionCurves.tapTick();
                                  context.push(
                                    RouteNames.dropDetailPath(item.dropId),
                                  );
                                },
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
