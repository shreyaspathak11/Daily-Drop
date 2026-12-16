import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:daily_drop/core/config/env_config.dart';
import 'package:daily_drop/core/constants/api_constants.dart';
import 'package:daily_drop/core/constants/route_names.dart';
import 'package:daily_drop/core/errors/app_failure.dart';
import 'package:daily_drop/core/extensions/build_context_x.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/app_bar/primary_app_bar.dart';
import 'package:daily_drop/core/widgets/dialog/confirmation_dialog.dart';
import 'package:daily_drop/core/widgets/guide/navigation_guide_sheet.dart';
import 'package:daily_drop/core/widgets/guide/section_guide_tip_card.dart';
import 'package:daily_drop/data/providers/app_providers.dart';
import 'package:daily_drop/presentation/features/audio_briefing/controller/audio_controller.dart';
import 'package:daily_drop/presentation/features/settings/widgets/options_account_card.dart';
import 'package:daily_drop/presentation/features/settings/widgets/options_appearance_card.dart';
import 'package:daily_drop/presentation/features/settings/widgets/options_audio_speed_card.dart';
import 'package:daily_drop/presentation/features/settings/widgets/options_creator_footer.dart';
import 'package:daily_drop/presentation/features/settings/widgets/options_image_quality_card.dart';
import 'package:daily_drop/presentation/features/settings/widgets/options_links_section.dart';
import 'package:daily_drop/presentation/features/settings/widgets/options_notifications_card.dart';
import 'package:daily_drop/presentation/features/settings/widgets/options_section_label.dart';
import 'package:daily_drop/presentation/features/settings/widgets/options_text_size_card.dart';

class OptionsScreen extends ConsumerWidget {
  const OptionsScreen({super.key});

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final session = ref.read(supabaseClientProvider).auth.currentSession;
    if (session == null) {
      await _openUrl(ApiConstants.webDeleteAccountUrl);
      return;
    }

    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'Delete Account?',
      message:
          'This permanently deletes your Daily Drop profile, comments, reactions, and login credentials. This action cannot be undone.',
      confirmText: 'Delete Forever',
      isDestructive: true,
    );

    if (!confirmed || !context.mounted) return;

    try {
      await ref.read(accountRepositoryProvider).deleteCurrentAccount();
      if (context.mounted) {
        context.showSnackMessage('Your Daily Drop account has been deleted.');
        context.go(RouteNames.home);
      }
    } on AppFailure catch (failure) {
      if (context.mounted) {
        context.showSnackMessage(failure.message);
      }
    } catch (_) {
      if (context.mounted) {
        context.showSnackMessage(
          'Network error while deleting account. Try again.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final prefs = ref.watch(preferencesProvider);
    final prefsNotifier = ref.read(preferencesProvider.notifier);
    final authAsync = ref.watch(authStateProvider);
    final user = authAsync.valueOrNull?.session?.user ??
        ref.read(supabaseClientProvider).auth.currentUser;

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          children: [
            const PrimaryAppBar(title: 'Options'),
            Expanded(
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  SizeConfig.relativeWidth(4.8),
                  SizeConfig.relativeHeight(0.8),
                  SizeConfig.relativeWidth(4.8),
                  SizeConfig.relativeHeight(4.0),
                ),
                children: [
                  const OptionsSectionLabel(label: 'ACCOUNT'),
                  OptionsAccountCard(
                    user: user,
                    onManageTap: () => context.push(RouteNames.login),
                  ),
                  SizeConfig.verticalSpacer(2.7),

                  const OptionsSectionLabel(label: 'APPEARANCE'),
                  OptionsAppearanceCard(
                    selectedTheme: prefs.theme,
                    onSelectTheme: prefsNotifier.setTheme,
                  ),
                  SizeConfig.verticalSpacer(2.7),

                  const OptionsSectionLabel(label: 'READING TEXT SIZE'),
                  OptionsTextSizeCard(
                    selectedSize: prefs.textSize,
                    bulletScale: prefs.bulletScale,
                    onSelectSize: prefsNotifier.setTextSize,
                  ),
                  SizeConfig.verticalSpacer(2.7),

                  const OptionsSectionLabel(label: 'IMAGE QUALITY & DATA SAVER'),
                  OptionsImageQualityCard(
                    selectedQuality: prefs.imageQuality,
                    onSelectQuality: prefsNotifier.setImageQuality,
                  ),
                  SizeConfig.verticalSpacer(2.7),

                  const OptionsSectionLabel(label: 'AUDIO BRIEFING SPEED'),
                  OptionsAudioSpeedCard(
                    selectedSpeed: prefs.audioSpeed,
                    onSelectSpeed: (speed) {
                      prefsNotifier.setAudioSpeed(speed);
                      ref.read(audioBriefingProvider.notifier).setSpeed(speed);
                    },
                  ),
                  SizeConfig.verticalSpacer(2.7),

                  const OptionsSectionLabel(label: 'NOTIFICATIONS'),
                  OptionsNotificationsCard(
                    enabled: prefs.notificationsEnabled,
                    onChanged: prefsNotifier.setNotificationsEnabled,
                  ),
                  SizeConfig.verticalSpacer(2.7),

                  const OptionsSectionLabel(label: 'APP & COMMUNITY'),
                  OptionsLinksSection(
                    items: [
                      OptionsLinkItem(
                        icon: LucideIcons.bookmark,
                        title: 'Saved Stories',
                        onTap: () => context.push(RouteNames.saved),
                      ),
                      OptionsLinkItem(
                        icon: LucideIcons.sparkles,
                        title: 'Replay Onboarding Tour',
                        onTap: () => context.push(RouteNames.onboarding),
                      ),
                      OptionsLinkItem(
                        icon: LucideIcons.compass,
                        title: 'Navigation Guide & Section Tips',
                        onTap: () async {
                          await resetAllSectionGuides(
                            ref.read(sharedPrefsProvider),
                          );
                          if (context.mounted) {
                            showNavigationGuideSheet(context);
                          }
                        },
                      ),
                      OptionsLinkItem(
                        icon: LucideIcons.share2,
                        title: 'Share Daily Drop',
                        onTap: () {
                          Share.share(
                            'Daily Drop — 60-second AI & Tech Shorts: ${EnvConfig.webAppUrl}',
                          );
                        },
                      ),
                      OptionsLinkItem(
                        icon: LucideIcons.messageSquare,
                        title: 'Send Feedback',
                        onTap: () => context.push(RouteNames.feedback),
                      ),
                    ],
                  ),
                  SizeConfig.verticalSpacer(2.7),

                  const OptionsSectionLabel(label: 'PRIVACY & LEGAL'),
                  Container(
                    margin: EdgeInsets.only(bottom: SizeConfig.h(10)),
                    padding: EdgeInsets.all(SizeConfig.r(13)),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(SizeConfig.r(18)),
                      border: Border.all(
                        color: const Color(0xFF10B981).withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          LucideIcons.shieldCheck,
                          size: SizeConfig.r(18),
                          color: const Color(0xFF10B981),
                        ),
                        SizeConfig.horizontalSpacer(2.5),
                        Expanded(
                          child: Text(
                            'Your details stay private: only your display name appears on chats & submissions. Your email and 👎 feedback are never visible to other users, with zero ad trackers and 1-tap account deletion below.',
                            style: TextStyle(
                              fontSize: SizeConfig.sp(11.5),
                              height: 1.45,
                              color: palette.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  OptionsLinksSection(
                    items: [
                      OptionsLinkItem(
                        icon: LucideIcons.shield,
                        title: 'Privacy Policy',
                        onTap: () => _openUrl(ApiConstants.privacyPolicyUrl),
                      ),
                      OptionsLinkItem(
                        icon: LucideIcons.trash2,
                        title: 'Delete Account',
                        isDestructive: true,
                        onTap: () => _confirmDeleteAccount(context, ref),
                      ),
                    ],
                  ),
                  SizeConfig.verticalSpacer(3.4),

                  OptionsCreatorFooter(
                    onCreatorTap: () => _openUrl(EnvConfig.creatorLinkedInUrl),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
