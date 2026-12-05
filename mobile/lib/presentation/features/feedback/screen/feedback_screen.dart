import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/widgets/voice_dictate_button.dart';
import 'package:daily_drop/data/providers/app_providers.dart';

const _feedbackCategories = <(String, String)>[
  ('idea', 'Idea'),
  ('bug', 'Bug'),
  ('ui', 'Design'),
  ('general', 'Other'),
];

class FeedbackScreen extends ConsumerStatefulWidget {
  const FeedbackScreen({super.key});

  @override
  ConsumerState<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends ConsumerState<FeedbackScreen> {
  final TextEditingController _messageController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();

  String _category = 'idea';
  int _rating = 5;
  bool _submitting = false;
  bool _submitted = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final email = ref.read(supabaseClientProvider).auth.currentUser?.email;
    if (email != null && email.isNotEmpty) {
      _emailController.text = email;
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final msg = _messageController.text.trim();
    if (msg.length < 2) {
      setState(() => _error = 'Please enter a short message.');
      return;
    }

    MotionCurves.impactLight();
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      await ref.read(feedbackRepositoryProvider).submitFeedback(
            category: _category,
            rating: _rating,
            message: msg,
            senderEmail: _emailController.text.trim(),
          );
      if (mounted) {
        setState(() => _submitted = true);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not send feedback. Please try again.');
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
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
            // Clean Minimal Header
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
                    'Feedback',
                    style: AppFonts.display(
                      size: 19,
                      weight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: _submitted
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color: DailyDropColors.signalGreen
                                    .withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                LucideIcons.check,
                                size: 30,
                                color: DailyDropColors.signalGreen,
                              ),
                            ),
                            const SizedBox(height: 18),
                            Text(
                              'Feedback Sent',
                              style: AppFonts.display(
                                size: 22,
                                weight: FontWeight.w700,
                                color: palette.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Thanks for helping make Daily Drop better.',
                              textAlign: TextAlign.center,
                              style: AppFonts.body(
                                size: 14,
                                color: palette.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 24),
                            FilledButton(
                              onPressed: () => context.canPop()
                                  ? context.pop()
                                  : context.go('/'),
                              style: FilledButton.styleFrom(
                                backgroundColor: palette.isLight
                                    ? const Color(0xFF0F172A)
                                    : DailyDropColors.electricSky,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 26,
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              child: const Text('Done'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
                      children: [
                        // Category Selector
                        Text(
                          'TOPIC',
                          style: AppFonts.label(
                            size: 10.5,
                            weight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: palette.textMuted,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            for (var i = 0;
                                i < _feedbackCategories.length;
                                i++) ...[
                              if (i > 0) const SizedBox(width: 8),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () {
                                    MotionCurves.tapTick();
                                    setState(
                                      () => _category = _feedbackCategories[i].$1,
                                    );
                                  },
                                  child: AnimatedContainer(
                                    duration: MotionCurves.fast,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: _category ==
                                              _feedbackCategories[i].$1
                                          ? (palette.isLight
                                              ? const Color(0xFF0F172A)
                                              : DailyDropColors.electricSky)
                                          : palette.surface,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: _category ==
                                                _feedbackCategories[i].$1
                                            ? Colors.transparent
                                            : palette.border,
                                      ),
                                    ),
                                    child: Text(
                                      _feedbackCategories[i].$2,
                                      style: AppFonts.label(
                                        size: 12,
                                        weight: _category ==
                                                _feedbackCategories[i].$1
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: _category ==
                                                _feedbackCategories[i].$1
                                            ? Colors.white
                                            : palette.textSecondary,
                                        letterSpacing: 0,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),

                        const SizedBox(height: 22),

                        // Star Rating
                        Text(
                          'RATING',
                          style: AppFonts.label(
                            size: 10.5,
                            weight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: palette.textMuted,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: List.generate(5, (index) {
                            final star = index + 1;
                            final selected = star <= _rating;
                            return Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: GestureDetector(
                                onTap: () {
                                  MotionCurves.tapTick();
                                  setState(() => _rating = star);
                                },
                                child: Icon(
                                  LucideIcons.star,
                                  size: 26,
                                  color: selected
                                      ? const Color(0xFFF59E0B)
                                      : palette.border,
                                ),
                              ),
                            );
                          }),
                        ),

                        const SizedBox(height: 22),

                        // Message Input + Local On-Device Voice Transcription
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'MESSAGE',
                              style: AppFonts.label(
                                size: 10.5,
                                weight: FontWeight.w700,
                                letterSpacing: 0.8,
                                color: palette.textMuted,
                              ),
                            ),
                            VoiceDictateButton(controller: _messageController),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _messageController,
                          minLines: 4,
                          maxLines: 7,
                          maxLength: 2000,
                          style: AppFonts.body(
                            size: 14,
                            color: palette.textPrimary,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Tell us what to improve or build next...',
                            hintStyle: AppFonts.body(
                              size: 14,
                              color: palette.textMuted,
                            ),
                            filled: true,
                            fillColor: palette.surface,
                            counterStyle: AppFonts.label(
                              size: 10.5,
                              color: palette.textMuted,
                            ),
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

                        const SizedBox(height: 14),

                        // Optional Email Input
                        Text(
                          'YOUR EMAIL (OPTIONAL)',
                          style: AppFonts.label(
                            size: 10.5,
                            weight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: palette.textMuted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          style: AppFonts.body(
                            size: 14,
                            color: palette.textPrimary,
                          ),
                          decoration: InputDecoration(
                            hintText: 'you@example.com',
                            hintStyle: AppFonts.body(
                              size: 14,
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

                        if (_error != null) ...[
                          const SizedBox(height: 14),
                          Text(
                            _error!,
                            style: AppFonts.body(
                              size: 13,
                              color: DailyDropColors.coralRose,
                            ),
                          ),
                        ],

                        const SizedBox(height: 24),

                        SizedBox(
                          height: 54,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: DailyDropColors.brandGradient,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: ElevatedButton(
                              onPressed: _submitting ? null : _send,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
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
                                      'Send Feedback',
                                      style: AppFonts.display(
                                        size: 15.5,
                                        weight: FontWeight.w700,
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
