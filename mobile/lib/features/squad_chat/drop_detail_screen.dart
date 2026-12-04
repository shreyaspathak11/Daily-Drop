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
import 'package:daily_drop/core/config/env_config.dart';
import 'package:daily_drop/core/models/drop_model.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/widgets/voice_dictate_button.dart';
import 'package:daily_drop/data/drops_repository.dart';
import 'package:daily_drop/data/preferences_provider.dart';
import 'package:daily_drop/features/audio_briefing/audio_briefing_sheet.dart';
import 'package:daily_drop/features/audio_briefing/audio_controller.dart';

class DropDetailScreen extends ConsumerStatefulWidget {
  const DropDetailScreen({
    super.key,
    required this.dropId,
  });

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
    _channel?.unsubscribe();
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _loadDetail() async {
    final repo = ref.read(dropsRepositoryProvider);
    try {
      final (drop, comments) = await repo.fetchDropDetail(widget.dropId);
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
        .channel('drop-detail-${widget.dropId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'comments',
          callback: (payload) {
            final rowDropId = payload.newRecord['drop_id']?.toString() ??
                payload.oldRecord['drop_id']?.toString();
            if (rowDropId == widget.dropId) {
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

    final updated = await ref
        .read(dropsRepositoryProvider)
        .toggleReaction(drop.id, emoji);
    if (updated == null) {
      if (mounted) context.push('/login');
      return;
    }
    if (mounted) {
      setState(() {
        _drop = drop.copyWith(reactions: updated);
      });
    }
  }

  Future<void> _postComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty || _posting) return;

    final user = ref.read(supabaseClientProvider).auth.currentUser;
    if (user == null) {
      context.push('/login');
      return;
    }

    setState(() => _posting = true);
    try {
      final created = await ref
          .read(dropsRepositoryProvider)
          .postComment(widget.dropId, text);
      if (created != null && mounted) {
        _commentController.clear();
        setState(() {
          _comments = [..._comments, created];
        });
      }
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  void _openStoryAudio() {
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

  void _goBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final drop = _drop;

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          children: [
            // Sticky Pinned Back Bar
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 14, 8),
              decoration: BoxDecoration(
                color: palette.background,
                border: Border(bottom: BorderSide(color: palette.border)),
              ),
              child: Row(
                children: [
                  TextButton.icon(
                    onPressed: _goBack,
                    icon: Icon(
                      LucideIcons.arrowLeft,
                      size: 16,
                      color: palette.textPrimary,
                    ),
                    label: Text(
                      'Back to Feed',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (drop != null)
                    IconButton(
                      onPressed: () {
                        Share.share(
                          '${drop.title}\n${EnvConfig.webAppUrl}/drop/${drop.id}',
                        );
                      },
                      icon: Icon(
                        LucideIcons.share2,
                        size: 17,
                        color: palette.textSecondary,
                      ),
                    ),
                ],
              ),
            ),

            // Body Content
            Expanded(
              child: _loading
                  ? const Center(
                      child: DropLoader(
                        compact: true,
                        label: 'Loading story & chat...',
                      ),
                    )
                  : drop == null
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Story not found.',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: _goBack,
                                child: const Text('Return to Shorts'),
                              ),
                            ],
                          ),
                        )
                      : ListView(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
                          children: [
                            // Meta Chips
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: palette.accentSoft,
                                    borderRadius: BorderRadius.circular(999),
                                    border:
                                        Border.all(color: palette.accentBorder),
                                  ),
                                  child: Text(
                                    drop.sourceLabel,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: palette.accent,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${drop.domain} · ${drop.relativeTime}',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12,
                                    color: palette.textMuted,
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 12),

                            // Shared-Element Hero Headline
                            Hero(
                              tag: 'drop-title-${drop.id}',
                              child: Material(
                                color: Colors.transparent,
                                child: Text(
                                  drop.title,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                    height: 1.22,
                                    letterSpacing: -0.4,
                                    color: palette.textPrimary,
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(height: 16),

                            // Summary Bullets Card
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: palette.surface,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: palette.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (final bullet in drop.cleanBullets)
                                    Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 10),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            margin: const EdgeInsets.only(
                                              top: 7,
                                              right: 10,
                                            ),
                                            width: 4.5,
                                            height: 4.5,
                                            decoration: BoxDecoration(
                                              color: palette.textMuted
                                                  .withValues(alpha: 0.55),
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          Expanded(
                                            child: Text(
                                              bullet,
                                              style: GoogleFonts.plusJakartaSans(
                                                fontSize: 14,
                                                height: 1.5,
                                                color: palette.textSecondary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 14),

                            // Action Bar: Listen & Read Original
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _openStoryAudio,
                                    icon: Icon(
                                      LucideIcons.headphones,
                                      size: 16,
                                      color: palette.accent,
                                    ),
                                    label: Text(
                                      'Listen',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontWeight: FontWeight.w600,
                                        color: palette.textPrimary,
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      side: BorderSide(color: palette.border),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: () async {
                                      final uri = Uri.tryParse(drop.url);
                                      if (uri != null) {
                                        await launchUrl(
                                          uri,
                                          mode: LaunchMode.externalApplication,
                                        );
                                      }
                                    },
                                    icon: const Icon(
                                      LucideIcons.externalLink,
                                      size: 15,
                                    ),
                                    label: const Text('Read Full Story'),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: palette.accent,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 14),

                            // Reactions Strip
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: drop.reactions.map((r) {
                                return GestureDetector(
                                  onTap: () => _toggleReaction(r.emoji),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: r.reactedByMe
                                          ? palette.accentSoft
                                          : palette.surface,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: r.reactedByMe
                                            ? palette.accentBorder
                                            : palette.border,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          r.emoji,
                                          style: const TextStyle(fontSize: 15),
                                        ),
                                        if (r.count > 0) ...[
                                          const SizedBox(width: 5),
                                          Text(
                                            '${r.count}',
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: r.reactedByMe
                                                  ? palette.accent
                                                  : palette.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),

                            const SizedBox(height: 22),

                            // Squad Chat Header
                            Row(
                              children: [
                                Icon(
                                  LucideIcons.messageSquare,
                                  size: 16,
                                  color: palette.accent,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Squad Chat (${_comments.length})',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: palette.textPrimary,
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 12),

                            if (_comments.isEmpty)
                              Container(
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(
                                  color: palette.surface,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: palette.border),
                                ),
                                child: Text(
                                  'No takes yet. Start the discussion below or tap the mic to dictate.',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    color: palette.textMuted,
                                  ),
                                ),
                              )
                            else
                              for (final comment in _comments)
                                Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: palette.surface,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: palette.border),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            comment.author.displayName,
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: palette.textPrimary,
                                            ),
                                          ),
                                          const Spacer(),
                                          Text(
                                            comment.relativeTime,
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: 10.5,
                                              color: palette.textMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        comment.content,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 13.5,
                                          height: 1.45,
                                          color: palette.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                            const SizedBox(height: 14),
                            Center(
                              child: TextButton.icon(
                                onPressed: _goBack,
                                icon: Icon(
                                  LucideIcons.arrowLeft,
                                  size: 14,
                                  color: palette.textMuted,
                                ),
                                label: Text(
                                  'Back to Shorts Feed',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: palette.textMuted,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
            ),

            // Bottom Comment Composer with Voice Dictation
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              decoration: BoxDecoration(
                color: palette.surface,
                border: Border(top: BorderSide(color: palette.border)),
              ),
              child: Row(
                children: [
                  VoiceDictateButton(
                    controller: _commentController,
                    compact: true,
                    onListeningChanged: (v) => setState(() => _isListening = v),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _commentController,
                      minLines: 1,
                      maxLines: 3,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13.5,
                        color: palette.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: _isListening
                            ? 'Listening...'
                            : 'Share your take...',
                        hintStyle: GoogleFonts.plusJakartaSans(
                          fontSize: 13.5,
                          color: palette.textMuted,
                        ),
                        filled: true,
                        fillColor: palette.background,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide(color: palette.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide(color: palette.border),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _postComment,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: DailyDropColors.brandGradient,
                        shape: BoxShape.circle,
                      ),
                      child: _posting
                          ? const Padding(
                              padding: EdgeInsets.all(11),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(
                              LucideIcons.send,
                              size: 16,
                              color: Colors.white,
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
