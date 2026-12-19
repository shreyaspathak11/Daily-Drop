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
import 'package:daily_drop/core/widgets/guide/section_guide_tip_card.dart';
import 'package:daily_drop/presentation/features/activity/controller/activity_controller.dart';
import 'package:daily_drop/presentation/features/activity/widgets/activity_event_card.dart';
import 'package:daily_drop/presentation/features/shell/screen/main_shell_screen.dart';

class ActivityScreen extends ConsumerStatefulWidget {
  const ActivityScreen({super.key, this.embeddedInShell = false});

  final bool embeddedInShell;

  @override
  ConsumerState<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends ConsumerState<ActivityScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(activityFeedProvider.notifier).loadIfNeeded(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final activity = ref.watch(activityFeedProvider);
    final controller = ref.read(activityFeedProvider.notifier);

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        top: !widget.embeddedInShell,
        bottom: !widget.embeddedInShell,
        child: Column(
          children: [
            PrimaryAppBar(
              title: 'Activity',
              showBackButton: !widget.embeddedInShell,
              actions: [
                IconButton(
                  onPressed: () => controller.loadIfNeeded(force: true),
                  icon: Icon(
                    LucideIcons.refreshCw,
                    size: SizeConfig.r(16),
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                SizeConfig.relativeWidth(4.8),
                SizeConfig.relativeHeight(0.6),
                SizeConfig.relativeWidth(4.8),
                SizeConfig.relativeHeight(1.0),
              ),
              child: const SectionGuideTipCard(
                sectionKey: 'activity',
                title: 'How Activity Works',
                tips: [
                  'See trending likes and comments across today\'s stories anonymously.',
                  'Tap any item to jump straight to that story on the Home feed. Manage Drop Alerts in Settings.',
                ],
              ),
            ),
            Expanded(
              child: activity.isLoading && activity.events.isEmpty
                  ? const Center(
                      child: DropLoader(
                        compact: true,
                        label: 'Loading community pulse...',
                      ),
                    )
                  : activity.events.isEmpty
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
                          onRefresh: () => controller.loadIfNeeded(force: true),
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
                            itemCount: activity.events.length,
                            separatorBuilder: (_, __) =>
                                SizeConfig.verticalSpacer(1.2),
                            itemBuilder: (context, index) {
                              final item = activity.events[index];
                              return ActivityEventCard(
                                item: item,
                                onTap: () {
                                  MotionCurves.tapTick();
                                  ref
                                      .read(
                                        feedJumpToDropSignalProvider.notifier,
                                      )
                                      .state = item.dropId;
                                  context.go(RouteNames.home);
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
