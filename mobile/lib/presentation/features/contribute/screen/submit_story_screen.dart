import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/constants/route_names.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/app_bar/primary_app_bar.dart';
import 'package:daily_drop/core/widgets/button/primary_button.dart';
import 'package:daily_drop/core/widgets/guide/section_guide_tip_card.dart';
import 'package:daily_drop/core/widgets/input_field/bordered_input_field.dart';
import 'package:daily_drop/core/widgets/keyboard_dismiss_on_tap.dart';
import 'package:daily_drop/core/widgets/surface/surface_card.dart';
import 'package:daily_drop/core/widgets/voice_dictate_button.dart';
import 'package:daily_drop/data/providers/app_providers.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';
import 'package:daily_drop/presentation/features/contribute/widgets/submit_link_preview_card.dart';
import 'package:daily_drop/presentation/features/contribute/widgets/submit_success_view.dart';

class SubmitStoryScreen extends ConsumerStatefulWidget {
  const SubmitStoryScreen({super.key});

  @override
  ConsumerState<SubmitStoryScreen> createState() => _SubmitStoryScreenState();
}

class _SubmitStoryScreenState extends ConsumerState<SubmitStoryScreen> {
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  Timer? _debounce;
  OgPreviewData? _preview;
  bool _loadingPreview = false;
  bool _notifyInstantly = false;
  bool _submitting = false;
  String? _submittedTitle;
  String? _error;

  @override
  void dispose() {
    _debounce?.cancel();
    _urlController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _onUrlChanged(String raw) {
    _debounce?.cancel();
    final trimmed = raw.trim();
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      setState(() {
        _preview = null;
        _loadingPreview = false;
      });
      return;
    }

    setState(() => _loadingPreview = true);
    _debounce = Timer(const Duration(milliseconds: 550), () async {
      final result =
          await ref.read(communityRepositoryProvider).fetchOgPreview(trimmed);
      if (mounted) {
        setState(() {
          _preview = result;
          _loadingPreview = false;
        });
      }
    });
  }

  Future<void> _submit() async {
    final url = _urlController.text.trim();
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      setState(
        () => _error = 'Please paste a valid https:// article or repo link.',
      );
      return;
    }

    final user = ref.read(supabaseClientProvider).auth.currentUser;
    if (user == null) {
      context.push(RouteNames.login);
      return;
    }

    MotionCurves.impactLight();
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final title = await ref.read(communityRepositoryProvider).submitStory(
            url: url,
            title: _preview?.title,
            squadNote: _noteController.text.trim(),
            notifyInstantly: _notifyInstantly,
            ogImageUrl: _preview?.image,
          );
      if (mounted) setState(() => _submittedTitle = title);
    } catch (err) {
      if (mounted) {
        setState(() => _error = err.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return KeyboardDismissOnTap(
      child: Scaffold(
        backgroundColor: palette.background,
        body: SafeArea(
          child: Column(
            children: [
              const PrimaryAppBar(title: 'Contribute a Story'),
              Expanded(
                child: _submittedTitle != null
                    ? SubmitSuccessView(
                        title: _submittedTitle!,
                        onBackToFeed: () => context.go(RouteNames.home),
                      )
                    : ListView(
                        physics: const BouncingScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          SizeConfig.relativeWidth(5.3),
                          SizeConfig.relativeHeight(1.2),
                          SizeConfig.relativeWidth(5.3),
                          SizeConfig.relativeHeight(3.5),
                        ),
                        children: [
                          const SectionGuideTipCard(
                            sectionKey: 'submit',
                            title: 'How Sharing a Story Works',
                            tips: [
                              'Paste any AI, engineering, or tech link — we auto-fetch its title and preview.',
                              'Add an optional note (or use the mic) so readers know why it matters.',
                              'Reviewed quickly before appearing on the main feed.',
                            ],
                          ),
                          SizeConfig.verticalSpacer(1.8),
                          Text(
                            'LINK',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: SizeConfig.sp(10.5),
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.7,
                              color: palette.textMuted,
                            ),
                          ),
                          SizeConfig.verticalSpacer(1.0),
                          BorderedInputField(
                            controller: _urlController,
                            hintText: 'https://...',
                            keyboardType: TextInputType.url,
                            onChanged: _onUrlChanged,
                            prefixIcon: Icon(
                              LucideIcons.link2,
                              size: SizeConfig.r(17),
                              color: palette.accent,
                            ),
                          ),

                          if (_loadingPreview) ...[
                            SizeConfig.verticalSpacer(1.5),
                            LinearProgressIndicator(
                              color: palette.accent,
                              backgroundColor: palette.surface,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ] else if (_preview != null) ...[
                            SizeConfig.verticalSpacer(1.5),
                            SubmitLinkPreviewCard(preview: _preview!),
                          ],
                          SizeConfig.verticalSpacer(2.5),

                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'NOTE (OPTIONAL)',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: SizeConfig.sp(10.5),
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.7,
                                  color: palette.textMuted,
                                ),
                              ),
                              VoiceDictateButton(controller: _noteController),
                            ],
                          ),
                          SizeConfig.verticalSpacer(1.0),
                          BorderedInputField(
                            controller: _noteController,
                            hintText: 'Add a quick insight for the community...',
                            minLines: 3,
                            maxLines: 5,
                          ),
                          SizeConfig.verticalSpacer(2.0),

                          SurfaceCard(
                            borderRadius: SizeConfig.r(16),
                            padding: EdgeInsets.symmetric(
                              horizontal: SizeConfig.relativeWidth(3.7),
                              vertical: SizeConfig.relativeHeight(0.7),
                            ),
                            child: SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              value: _notifyInstantly,
                              activeTrackColor: palette.accent,
                              onChanged: (v) =>
                                  setState(() => _notifyInstantly = v),
                              title: Text(
                                'Breaking drop',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: SizeConfig.sp(14),
                                  fontWeight: FontWeight.w700,
                                  color: palette.textPrimary,
                                ),
                              ),
                            ),
                          ),

                          if (_error != null) ...[
                            SizeConfig.verticalSpacer(1.7),
                            Text(
                              _error!,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: SizeConfig.sp(13),
                                color: DailyDropColors.coralRose,
                              ),
                            ),
                          ],
                          SizeConfig.verticalSpacer(2.7),

                          PrimaryButton(
                            buttonText: 'Drop Story for Review',
                            useGradient: true,
                            borderRadius: SizeConfig.r(18),
                            isLoading: _submitting,
                            onPressed: _submit,
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
