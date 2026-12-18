import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:daily_drop/core/animations/drop_loader.dart';
import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/constants/api_constants.dart';
import 'package:daily_drop/core/constants/route_names.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/share_copy.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/core/widgets/app_bar/primary_app_bar.dart';
import 'package:daily_drop/core/widgets/button/primary_button.dart';
import 'package:daily_drop/core/widgets/keyboard_dismiss_on_tap.dart';
import 'package:daily_drop/core/widgets/sign_in_prompt_dialog.dart';
import 'package:daily_drop/data/providers/app_providers.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';
import 'package:daily_drop/presentation/features/audio_briefing/controller/audio_controller.dart';
import 'package:daily_drop/presentation/features/audio_briefing/widgets/audio_briefing_sheet.dart';
import 'package:daily_drop/presentation/features/squad_chat/widgets/drop_detail_article_header.dart';
import 'package:daily_drop/presentation/features/squad_chat/widgets/drop_detail_comments_section.dart';
import 'package:daily_drop/presentation/features/squad_chat/widgets/drop_detail_composer_bar.dart';
import 'package:daily_drop/presentation/features/squad_chat/widgets/drop_detail_reactions_strip.dart';

class DropDetailScreen extends ConsumerStatefulWidget {
  const DropDetailScreen({super.key, required this.dropId});

  final String dropId;

  @override
  ConsumerState<DropDetailScreen> createState() => _DropDetailScreenState();
}

class _DropDetailScreenState extends ConsumerState<DropDetailScreen> {
  final TextEditingController _commentController = TextEditingController();
  DropItem? _drop;
  List<CommentItem> _comments = const [];
  bool _loading = true;
  bool _posting = false;
  bool _isListening = false;
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _loadDetail();
    _subscribeRealtime();
  }

  @override
  void dispose() {
    if (_channel != null) {
      ref.read(supabaseClientProvider).removeChannel(_channel!);
    }
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _loadDetail() async {
    try {
      final (drop, comments) =
          await ref.read(dropsRepositoryProvider).fetchDropDetail(widget.dropId);
      if (mounted) {
        setState(() {
          _drop = drop;
          _comments = comments;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _subscribeRealtime() {
    final client = ref.read(supabaseClientProvider);
    _channel = client
        .channel('flutter-drop-chat-${widget.dropId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'comments',
          callback: (payload) {
            if (payload.newRecord['drop_id']?.toString() == widget.dropId) {
              _loadDetail();
            }
          },
        )
        .subscribe();
  }

  Future<void> _toggleReaction(String emoji) async {
    final drop = _drop;
    if (drop == null) return;
    MotionCurves.tapTick();

    final optimistic = DropItem.applyOptimisticReactionToggle(
      drop.reactions,
      emoji,
    );
    setState(() => _drop = drop.copyWith(reactions: optimistic));

    final updated = await ref
        .read(communityRepositoryProvider)
        .toggleReaction(drop.id, emoji);
    if (updated == null) {
      if (mounted) {
        setState(() => _drop = drop);
        context.push(RouteNames.login);
      }
      return;
    }
    if (mounted) {
      setState(() => _drop = drop.copyWith(reactions: updated));
    }
  }

  Future<void> _postComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty || _posting) return;

    final user = ref.read(supabaseClientProvider).auth.currentUser;
    if (user == null) {
      showSignInPromptDialog(
        context,
        title: 'Sign in to join chat',
        message: 'To post in Squad Chat, please sign in.',
        icon: LucideIcons.messageSquare,
      );
      return;
    }

    setState(() => _posting = true);
    try {
      final created = await ref
          .read(communityRepositoryProvider)
          .postComment(widget.dropId, text);
      if (created != null && mounted) {
        _commentController.clear();
        setState(() => _comments = [..._comments, created]);
      }
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  void _openStoryAudio() {
    final user = ref.read(supabaseClientProvider).auth.currentUser;
    if (user == null) {
      showSignInPromptDialog(context);
      return;
    }
    final drop = _drop;
    if (drop == null) return;
    final audio = ref.read(audioBriefingProvider.notifier);
    audio.preparePlaylist(
      drops: [drop],
      mode: AudioBriefingMode.single,
      singleDropId: drop.id,
      speed: ref.read(preferencesProvider).audioSpeed,
    );
    audio.playCurrent();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AudioBriefingSheet(),
    );
  }

  Future<void> _openOriginalSource(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _goBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(RouteNames.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final drop = _drop;

    return Scaffold(
      backgroundColor: palette.background,
      body: KeyboardDismissOnTap(
        child: SafeArea(
          child: Column(
            children: [
              PrimaryAppBar(
                title: 'Back to Feed',
                onBack: _goBack,
                actions: [
                  if (drop != null)
                    IconButton(
                      onPressed: () {
                        Share.share(
                          ShareCopy.post(
                            title: drop.title,
                            url: ApiConstants.dropShareUrl(drop.id),
                          ),
                          subject: drop.title,
                        );
                      },
                      icon: Icon(
                        LucideIcons.share2,
                        size: SizeConfig.r(18),
                        color: palette.textSecondary,
                      ),
                    ),
                ],
              ),
              Divider(height: 1, color: palette.border),
              Expanded(
                child: _loading
                    ? const Center(
                        child: DropLoader(
                          label: 'Opening story & squad chat...',
                          sublabel: 'Loading summary, reactions, and discussion',
                        ),
                      )
                    : drop == null
                        ? _buildNotFound(palette)
                        : ListView(
                            physics: const BouncingScrollPhysics(),
                            padding: EdgeInsets.fromLTRB(
                              SizeConfig.relativeWidth(4.8),
                              SizeConfig.relativeHeight(2.0),
                              SizeConfig.relativeWidth(4.8),
                              SizeConfig.relativeHeight(3.0),
                            ),
                            children: [
                              DropDetailArticleHeader(
                                drop: drop,
                                onListen: _openStoryAudio,
                                onReadOriginal: () =>
                                    _openOriginalSource(drop.url),
                              ),
                              SizeConfig.verticalSpacer(1.8),
                              DropDetailReactionsStrip(
                                reactions: drop.reactions,
                                onToggle: _toggleReaction,
                              ),
                              SizeConfig.verticalSpacer(2.6),
                              DropDetailCommentsSection(comments: _comments),
                              SizeConfig.verticalSpacer(1.8),
                              Center(
                                child: TextButton.icon(
                                  onPressed: _goBack,
                                  icon: Icon(
                                    LucideIcons.arrowLeft,
                                    size: SizeConfig.r(14),
                                    color: palette.textMuted,
                                  ),
                                  label: Text(
                                    'Back to Shorts Feed',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: SizeConfig.sp(12.5),
                                      fontWeight: FontWeight.w600,
                                      color: palette.textMuted,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
              ),
              DropDetailComposerBar(
                controller: _commentController,
                isListening: _isListening,
                isPosting: _posting,
                onListeningChanged: (v) => setState(() => _isListening = v),
                onSubmit: _postComment,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNotFound(AppPalette palette) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: SizeConfig.relativeWidth(10)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Story not found.',
              style: GoogleFonts.plusJakartaSans(
                fontSize: SizeConfig.sp(16),
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
            SizeConfig.verticalSpacer(1.6),
            PrimaryButton(
              buttonText: 'Return to Shorts',
              buttonWidth: SizeConfig.relativeWidth(50),
              onPressed: _goBack,
            ),
          ],
        ),
      ),
    );
  }
}
