import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:lucide_icons/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/config/env_config.dart';
import 'package:daily_drop/core/models/preferences_model.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/data/drops_repository.dart';
import 'package:daily_drop/data/preferences_provider.dart';
import 'package:daily_drop/features/audio_briefing/audio_controller.dart';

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
    final supabase = ref.read(supabaseClientProvider);
    final session = supabase.auth.currentSession;
    if (session == null) {
      await _openUrl('${EnvConfig.webAppUrl}/delete-account');
      return;
    }

    final palette = context.palette;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          'Delete Account?',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w800,
            color: palette.textPrimary,
          ),
        ),
        content: Text(
          'This permanently deletes your Daily Drop profile, comments, reactions, and login credentials. This action cannot be undone.',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 13.5,
            height: 1.5,
            color: palette.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              'Cancel',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w600,
                color: palette.textMuted,
              ),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE11D48),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'Delete Forever',
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      final response = await http
          .delete(
            Uri.parse('${EnvConfig.webAppUrl}/api/account/delete'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${session.accessToken}',
            },
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        await supabase.auth.signOut();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Your Daily Drop account has been deleted.'),
            ),
          );
          context.go('/');
        }
        return;
      }

      String message = 'Could not delete account right now.';
      try {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        if (decoded['error'] is String) {
          message = decoded['error'] as String;
        }
      } catch (_) {}

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Network error while deleting account. Try again.'),
          ),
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
    final user =
        authAsync.valueOrNull?.session?.user ??
        ref.read(supabaseClientProvider).auth.currentUser;

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          children: [
            // Instant Header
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
                    'Options',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 32),
                children: [
                  // ACCOUNT CARD
                  _SectionLabel(label: 'ACCOUNT'),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: palette.border),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: palette.accentSoft,
                          child: Icon(
                            LucideIcons.user,
                            size: 18,
                            color: palette.accent,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user != null
                                    ? ((user.userMetadata?['full_name']
                                            as String?) ??
                                        user.email ??
                                        'Signed In')
                                    : 'Guest Mode',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textPrimary,
                                ),
                              ),
                              Text(
                                user != null
                                    ? (user.email ?? '')
                                    : 'Not signed in',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  color: palette.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => context.push('/login'),
                          child: Text(
                            user != null ? 'Manage' : 'Sign In',
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w700,
                              color: palette.accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  // THEME SELECTOR (Light default / Dark / AMOLED)
                  _SectionLabel(label: 'APPEARANCE'),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: palette.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _ChoiceChipButton(
                              label: 'Light',
                              icon: LucideIcons.sun,
                              selected: prefs.theme == AppThemeMode.light,
                              onTap: () {
                                MotionCurves.tapTick();
                                prefsNotifier.setTheme(AppThemeMode.light);
                              },
                            ),
                            const SizedBox(width: 8),
                            _ChoiceChipButton(
                              label: 'Dark',
                              icon: LucideIcons.moon,
                              selected: prefs.theme == AppThemeMode.dark,
                              onTap: () {
                                MotionCurves.tapTick();
                                prefsNotifier.setTheme(AppThemeMode.dark);
                              },
                            ),
                            const SizedBox(width: 8),
                            _ChoiceChipButton(
                              label: 'AMOLED',
                              icon: LucideIcons.sparkles,
                              selected: prefs.theme == AppThemeMode.amoled,
                              onTap: () {
                                MotionCurves.tapTick();
                                prefsNotifier.setTheme(AppThemeMode.amoled);
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  // TEXT SIZE WITH LIVE PREVIEW
                  _SectionLabel(label: 'READING TEXT SIZE'),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: palette.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _ChoiceChipButton(
                              label: 'Small',
                              selected: prefs.textSize == TextSizeOption.small,
                              onTap: () {
                                MotionCurves.tapTick();
                                prefsNotifier.setTextSize(TextSizeOption.small);
                              },
                            ),
                            const SizedBox(width: 8),
                            _ChoiceChipButton(
                              label: 'Medium',
                              selected: prefs.textSize == TextSizeOption.medium,
                              onTap: () {
                                MotionCurves.tapTick();
                                prefsNotifier
                                    .setTextSize(TextSizeOption.medium);
                              },
                            ),
                            const SizedBox(width: 8),
                            _ChoiceChipButton(
                              label: 'Large',
                              selected: prefs.textSize == TextSizeOption.large,
                              onTap: () {
                                MotionCurves.tapTick();
                                prefsNotifier.setTextSize(TextSizeOption.large);
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: palette.background,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: palette.border),
                          ),
                          child: Text(
                            'Sample summary text size.',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13.5 * prefs.bulletScale,
                              height: 1.45,
                              color: palette.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  // IMAGE QUALITY
                  _SectionLabel(label: 'IMAGE QUALITY & DATA SAVER'),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: palette.border),
                    ),
                    child: Row(
                      children: [
                        _ChoiceChipButton(
                          label: 'HD',
                          selected:
                              prefs.imageQuality == ImageQualityOption.hd,
                          onTap: () {
                            MotionCurves.tapTick();
                            prefsNotifier
                                .setImageQuality(ImageQualityOption.hd);
                          },
                        ),
                        const SizedBox(width: 8),
                        _ChoiceChipButton(
                          label: 'Standard',
                          selected:
                              prefs.imageQuality == ImageQualityOption.standard,
                          onTap: () {
                            MotionCurves.tapTick();
                            prefsNotifier
                                .setImageQuality(ImageQualityOption.standard);
                          },
                        ),
                        const SizedBox(width: 8),
                        _ChoiceChipButton(
                          label: 'Text Only',
                          selected:
                              prefs.imageQuality == ImageQualityOption.textOnly,
                          onTap: () {
                            MotionCurves.tapTick();
                            prefsNotifier
                                .setImageQuality(ImageQualityOption.textOnly);
                          },
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  // AUDIO BRIEFING SPEED
                  _SectionLabel(label: 'AUDIO BRIEFING SPEED'),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: palette.border),
                    ),
                    child: Row(
                      children: [
                        for (var i = 0;
                            i < AudioBriefingNotifier.supportedSpeeds.length;
                            i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          _ChoiceChipButton(
                            label:
                                '${AudioBriefingNotifier.supportedSpeeds[i]}x'
                                    .replaceAll('.0x', 'x'),
                            selected: (prefs.audioSpeed -
                                        AudioBriefingNotifier
                                            .supportedSpeeds[i])
                                    .abs() <
                                0.01,
                            onTap: () {
                              final sp =
                                  AudioBriefingNotifier.supportedSpeeds[i];
                              MotionCurves.tapTick();
                              prefsNotifier.setAudioSpeed(sp);
                              ref
                                  .read(audioBriefingProvider.notifier)
                                  .setSpeed(sp);
                            },
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  // NOTIFICATIONS (new drops only)
                  _SectionLabel(label: 'NOTIFICATIONS'),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: palette.border),
                    ),
                    child: SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      value: prefs.notificationsEnabled,
                      activeTrackColor: palette.accent,
                      onChanged: (enabled) {
                        MotionCurves.tapTick();
                        prefsNotifier.setNotificationsEnabled(enabled);
                      },
                      secondary: Icon(
                        LucideIcons.bell,
                        size: 18,
                        color: palette.textSecondary,
                      ),
                      title: Text(
                        'New Story Alerts',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 22),

                  // QUICK ACTIONS
                  _SectionLabel(label: 'APP & COMMUNITY'),
                  Container(
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: palette.border),
                    ),
                    child: Column(
                      children: [
                        _ActionTile(
                          icon: LucideIcons.bookmark,
                          title: 'Saved Stories',
                          onTap: () => context.push('/saved'),
                        ),
                        Divider(height: 1, color: palette.border),
                        _ActionTile(
                          icon: LucideIcons.sparkles,
                          title: 'Replay Onboarding Tour',
                          onTap: () => context.push('/onboarding'),
                        ),
                        Divider(height: 1, color: palette.border),
                        _ActionTile(
                          icon: LucideIcons.share2,
                          title: 'Share Daily Drop',
                          onTap: () {
                            Share.share(
                              'Daily Drop — 60-second AI & Tech Shorts: ${EnvConfig.webAppUrl}',
                            );
                          },
                        ),
                        Divider(height: 1, color: palette.border),
                        _ActionTile(
                          icon: LucideIcons.messageSquare,
                          title: 'Send Feedback',
                          onTap: () => context.push('/feedback'),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  // PRIVACY & LEGAL
                  _SectionLabel(label: 'PRIVACY & LEGAL'),
                  Container(
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: palette.border),
                    ),
                    child: Column(
                      children: [
                        _ActionTile(
                          icon: LucideIcons.shield,
                          title: 'Privacy Policy',
                          onTap: () => _openUrl('${EnvConfig.webAppUrl}/privacy'),
                        ),
                        Divider(height: 1, color: palette.border),
                        _ActionTile(
                          icon: LucideIcons.trash2,
                          title: 'Delete Account',
                          isDestructive: true,
                          onTap: () => _confirmDeleteAccount(context, ref),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 28),

                  // CREATOR FOOTER WITH CLICKABLE LINKEDIN
                  Center(
                    child: RichText(
                      textAlign: TextAlign.center,
                      text: TextSpan(
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          color: palette.textMuted,
                        ),
                        children: [
                          const TextSpan(text: 'Made with ❤️ by '),
                          TextSpan(
                            text: 'Shreyas Pathak',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: palette.accent,
                              decoration: TextDecoration.underline,
                            ),
                            recognizer: TapGestureRecognizer()
                              ..onTap = () =>
                                  _openUrl(EnvConfig.creatorLinkedInUrl),
                          ),
                          const TextSpan(text: ' for tech enthusiasts'),
                        ],
                      ),
                    ),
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        label,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: palette.textMuted,
        ),
      ),
    );
  }
}

class _ChoiceChipButton extends StatelessWidget {
  const _ChoiceChipButton({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: MotionCurves.fast,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? (palette.isLight
                    ? const Color(0xFF0F172A)
                    : DailyDropColors.electricSky)
                : palette.background,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: selected ? Colors.transparent : palette.border,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 13,
                  color: selected ? Colors.white : palette.textSecondary,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? Colors.white : palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.isDestructive = false,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    const destructiveColor = Color(0xFFE11D48);
    return ListTile(
      onTap: onTap,
      leading: Icon(
        icon,
        size: 18,
        color: isDestructive ? destructiveColor : palette.textSecondary,
      ),
      title: Text(
        title,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: isDestructive ? destructiveColor : palette.textPrimary,
        ),
      ),
      trailing: Icon(
        LucideIcons.chevronRight,
        size: 16,
        color: isDestructive ? destructiveColor : palette.textMuted,
      ),
    );
  }
}

