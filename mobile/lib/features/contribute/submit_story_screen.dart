import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/widgets/voice_dictate_button.dart';
import 'package:daily_drop/data/drops_repository.dart';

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
          await ref.read(dropsRepositoryProvider).fetchOgPreview(trimmed);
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
      setState(() => _error = 'Please paste a valid https:// article or repo link.');
      return;
    }

    final user = ref.read(supabaseClientProvider).auth.currentUser;
    if (user == null) {
      context.push('/login');
      return;
    }

    MotionCurves.impactLight();
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final title = await ref.read(dropsRepositoryProvider).submitStory(
            url: url,
            title: _preview?.title,
            squadNote: _noteController.text.trim(),
            notifyInstantly: _notifyInstantly,
            ogImageUrl: _preview?.image,
          );
      if (mounted) {
        setState(() => _submittedTitle = title);
      }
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

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          children: [
            // Header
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
                    'Contribute a Story',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: _submittedTitle != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 68,
                              height: 68,
                              decoration: BoxDecoration(
                                color: DailyDropColors.signalGreen
                                    .withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                LucideIcons.checkCircle2,
                                size: 34,
                                color: DailyDropColors.signalGreen,
                              ),
                            ),
                            const SizedBox(height: 18),
                            Text(
                              'Story Dropped!',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: palette.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '"$_submittedTitle" is queued for AI summarization and review.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 14,
                                height: 1.5,
                                color: palette.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 24),
                            FilledButton(
                              onPressed: () => context.go('/'),
                              style: FilledButton.styleFrom(
                                backgroundColor: palette.accent,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: const Text('Back to Shorts Feed'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
                      children: [
                        Text(
                          'Found a breakthrough paper, repo, or AI launch? Drop the link and we will summarize it into a 60-second Short.',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13.5,
                            height: 1.5,
                            color: palette.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 20),

                        // URL Input
                        Text(
                          'ARTICLE OR REPO URL',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                            color: palette.textMuted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _urlController,
                          onChanged: _onUrlChanged,
                          keyboardType: TextInputType.url,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            color: palette.textPrimary,
                          ),
                          decoration: InputDecoration(
                            hintText: 'https://...',
                            hintStyle: GoogleFonts.plusJakartaSans(
                              color: palette.textMuted,
                            ),
                            prefixIcon: Icon(
                              LucideIcons.link2,
                              size: 17,
                              color: palette.accent,
                            ),
                            filled: true,
                            fillColor: palette.surface,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide(color: palette.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide(color: palette.border),
                            ),
                          ),
                        ),

                        // Live OG Preview Card
                        if (_loadingPreview) ...[
                          const SizedBox(height: 12),
                          LinearProgressIndicator(
                            color: palette.accent,
                            backgroundColor: palette.surface,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ] else if (_preview != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              color: palette.surface,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: palette.accentBorder),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (_preview!.image != null)
                                  CachedNetworkImage(
                                    imageUrl: _preview!.image!,
                                    height: 140,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                    errorWidget: (_, __, ___) =>
                                        const SizedBox.shrink(),
                                  ),
                                Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _preview!.siteName.toUpperCase(),
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: palette.accent,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _preview!.title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                          color: palette.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: 20),

                        // Optional Note + Voice Dictation
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'WHY THIS MATTERS (OPTIONAL)',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.7,
                                color: palette.textMuted,
                              ),
                            ),
                            VoiceDictateButton(controller: _noteController),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _noteController,
                          minLines: 3,
                          maxLines: 5,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            color: palette.textPrimary,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Add a quick insight for the community...',
                            hintStyle: GoogleFonts.plusJakartaSans(
                              color: palette.textMuted,
                            ),
                            filled: true,
                            fillColor: palette.surface,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide(color: palette.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide(color: palette.border),
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Instant Notify Switch
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: palette.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: palette.border),
                          ),
                          child: SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            value: _notifyInstantly,
                            activeTrackColor: palette.accent,
                            onChanged: (v) =>
                                setState(() => _notifyInstantly = v),
                            title: Text(
                              'Mark as breaking drop',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: palette.textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              'Prioritize for immediate review',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                color: palette.textMuted,
                              ),
                            ),
                          ),
                        ),

                        if (_error != null) ...[
                          const SizedBox(height: 14),
                          Text(
                            _error!,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              color: DailyDropColors.coralRose,
                            ),
                          ),
                        ],

                        const SizedBox(height: 22),

                        SizedBox(
                          height: 54,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: DailyDropColors.brandGradient,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: ElevatedButton(
                              onPressed: _submitting ? null : _submit,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                              ),
                              child: _submitting
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(
                                      'Drop Story for Review',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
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
