import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/constants/route_names.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/app_bar/primary_app_bar.dart';
import 'package:daily_drop/core/widgets/button/primary_button.dart';
import 'package:daily_drop/core/widgets/input_field/bordered_input_field.dart';
import 'package:daily_drop/core/widgets/keyboard_dismiss_on_tap.dart';
import 'package:daily_drop/core/widgets/voice_dictate_button.dart';
import 'package:daily_drop/data/providers/app_providers.dart';
import 'package:daily_drop/presentation/features/feedback/widgets/feedback_category_picker.dart';
import 'package:daily_drop/presentation/features/feedback/widgets/feedback_rating_row.dart';
import 'package:daily_drop/presentation/features/feedback/widgets/feedback_success_view.dart';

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
      if (mounted) setState(() => _submitted = true);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not send feedback. Please try again.');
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
              const PrimaryAppBar(title: 'Feedback'),
              Expanded(
                child: _submitted
                    ? FeedbackSuccessView(
                        onDone: () => context.canPop()
                            ? context.pop()
                            : context.go(RouteNames.home),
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
                          FeedbackCategoryPicker(
                            selectedCategory: _category,
                            onSelectCategory: (value) =>
                                setState(() => _category = value),
                          ),
                          SizeConfig.verticalSpacer(2.7),

                          FeedbackRatingRow(
                            rating: _rating,
                            onRatingChanged: (value) =>
                                setState(() => _rating = value),
                          ),
                          SizeConfig.verticalSpacer(2.7),

                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'MESSAGE',
                                style: AppFonts.label(
                                  size: SizeConfig.sp(10.5),
                                  weight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                  color: palette.textMuted,
                                ),
                              ),
                              VoiceDictateButton(controller: _messageController),
                            ],
                          ),
                          SizeConfig.verticalSpacer(1.0),
                          BorderedInputField(
                            controller: _messageController,
                            hintText: 'Tell us what to improve or build next...',
                            minLines: 4,
                            maxLines: 7,
                            maxLength: 2000,
                          ),
                          SizeConfig.verticalSpacer(1.7),

                          Text(
                            'YOUR EMAIL (OPTIONAL)',
                            style: AppFonts.label(
                              size: SizeConfig.sp(10.5),
                              weight: FontWeight.w700,
                              letterSpacing: 0.8,
                              color: palette.textMuted,
                            ),
                          ),
                          SizeConfig.verticalSpacer(1.0),
                          BorderedInputField(
                            controller: _emailController,
                            hintText: 'you@example.com',
                            keyboardType: TextInputType.emailAddress,
                          ),

                          if (_error != null) ...[
                            SizeConfig.verticalSpacer(1.7),
                            Text(
                              _error!,
                              style: AppFonts.body(
                                size: SizeConfig.sp(13),
                                color: DailyDropColors.coralRose,
                              ),
                            ),
                          ],
                          SizeConfig.verticalSpacer(3.0),

                          PrimaryButton(
                            buttonText: 'Send Feedback',
                            useGradient: true,
                            isLoading: _submitting,
                            onPressed: _send,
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
