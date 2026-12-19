import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/animations/motion_curves.dart';
import 'package:daily_drop/core/constants/route_names.dart';
import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/data/providers/app_providers.dart';
import 'package:daily_drop/domain/entities/drop_entity.dart';

Future<void> showCommentsBottomSheet(
  BuildContext context, {
  required DropItem drop,
  required VoidCallback onCommentAdded,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _CommentsBottomSheet(
      drop: drop,
      onCommentAdded: onCommentAdded,
    ),
  );
}

class _CommentsBottomSheet extends ConsumerStatefulWidget {
  const _CommentsBottomSheet({
    required this.drop,
    required this.onCommentAdded,
  });

  final DropItem drop;
  final VoidCallback onCommentAdded;

  @override
  ConsumerState<_CommentsBottomSheet> createState() =>
      _CommentsBottomSheetState();
}

class _CommentsBottomSheetState extends ConsumerState<_CommentsBottomSheet> {
  static const int _pageSize = 10;

  final TextEditingController _inputController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  List<CommentItem> _comments = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  bool _submitting = false;
  int _offset = 0;

  String? _replyingToCommentId;
  String? _replyingToName;

  @override
  void initState() {
    super.initState();
    _loadComments(append: false);
  }

  @override
  void dispose() {
    _inputController.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadComments({required bool append}) async {
    if (append) {
      if (_loadingMore || !_hasMore) return;
      setState(() => _loadingMore = true);
    } else {
      setState(() => _loading = true);
    }

    try {
      final repo = ref.read(communityRepositoryProvider);
      final (items, hasMore) = await repo.fetchDropCommentsPage(
        widget.drop.id,
        limit: _pageSize,
        offset: append ? _offset : 0,
      );
      if (!mounted) return;
      setState(() {
        if (append) {
          final seen = _comments.map((c) => c.id).toSet();
          _comments = [
            ..._comments,
            ...items.where((c) => !seen.contains(c.id)),
          ];
        } else {
          _comments = items;
        }
        _offset = _comments.length;
        _hasMore = hasMore;
        _loading = false;
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  Future<void> _toggleLike(CommentItem comment) async {
    if (ref.read(supabaseClientProvider).auth.currentUser == null) {
      Navigator.of(context).pop();
      context.push(RouteNames.login);
      return;
    }

    MotionCurves.tapTick();
    setState(() {
      _comments = _comments.map((c) {
        if (c.id != comment.id) return c;
        final nextLiked = !c.likedByMe;
        return c.copyWith(
          likedByMe: nextLiked,
          likeCount: (c.likeCount + (nextLiked ? 1 : -1)).clamp(0, 999999),
        );
      }).toList();
    });

    try {
      final result = await ref
          .read(communityRepositoryProvider)
          .toggleCommentLike(comment.id);
      if (result != null && mounted) {
        final (count, liked) = result;
        setState(() {
          _comments = _comments
              .map(
                (c) => c.id == comment.id
                    ? c.copyWith(likeCount: count, likedByMe: liked)
                    : c,
              )
              .toList();
        });
      }
    } catch (_) {
      // Keep optimistic state on transient failure
    }
  }

  void _startReply(CommentItem comment) {
    MotionCurves.tapTick();
    setState(() {
      _replyingToCommentId = comment.id;
      _replyingToName = comment.author.displayName;
    });
    _focusNode.requestFocus();
  }

  Future<void> _submit() async {
    final text = _inputController.text.trim();
    if (text.isEmpty || _submitting) return;

    if (ref.read(supabaseClientProvider).auth.currentUser == null) {
      Navigator.of(context).pop();
      context.push(RouteNames.login);
      return;
    }

    setState(() => _submitting = true);
    try {
      final created = await ref.read(communityRepositoryProvider).postComment(
            widget.drop.id,
            text,
            parentId: _replyingToCommentId,
          );
      if (!mounted) return;
      if (created != null) {
        MotionCurves.impactLight();
        setState(() {
          if (!_comments.any((c) => c.id == created.id)) {
            _comments = [..._comments, created];
            _offset = _comments.length;
          }
          _inputController.clear();
          _replyingToCommentId = null;
          _replyingToName = null;
        });
        widget.onCommentAdded();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollController.hasClients) {
            _scrollController.animateTo(
              _scrollController.position.maxScrollExtent + 80,
              duration: MotionCurves.fast,
              curve: Curves.easeOut,
            );
          }
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  List<(CommentItem, List<CommentItem>)> _buildThreads() {
    final roots = <CommentItem>[];
    final repliesByParent = <String, List<CommentItem>>{};
    for (final c in _comments) {
      if (c.parentId != null && c.parentId!.isNotEmpty) {
        repliesByParent.putIfAbsent(c.parentId!, () => []).add(c);
      } else {
        roots.add(c);
      }
    }
    final rootIds = roots.map((r) => r.id).toSet();
    for (final c in _comments) {
      if (c.parentId != null &&
          c.parentId!.isNotEmpty &&
          !rootIds.contains(c.parentId)) {
        roots.add(c);
      }
    }
    return roots
        .map((r) => (r, repliesByParent[r.id] ?? const <CommentItem>[]))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final sheetHeight = MediaQuery.sizeOf(context).height * 0.72;
    final threads = _buildThreads();
    final flatRows = <(CommentItem, bool)>[
      for (final (root, replies) in threads) ...[
        (root, false),
        for (final reply in replies) (reply, true),
      ],
    ];

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        height: sheetHeight,
        decoration: BoxDecoration(
          color: palette.background,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(SizeConfig.r(26)),
          ),
          border: Border(
            top: BorderSide(color: palette.border),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              // Handle + header
              Padding(
                padding: EdgeInsets.fromLTRB(
                  SizeConfig.w(16),
                  SizeConfig.h(10),
                  SizeConfig.w(12),
                  SizeConfig.h(10),
                ),
                child: Column(
                  children: [
                    Container(
                      width: SizeConfig.w(40),
                      height: SizeConfig.h(4),
                      decoration: BoxDecoration(
                        color: palette.border,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    SizedBox(height: SizeConfig.h(10)),
                    Row(
                      children: [
                        Text(
                          'Comments',
                          style: AppFonts.display(
                            size: SizeConfig.sp(15.5),
                            weight: FontWeight.w800,
                            color: palette.textPrimary,
                          ),
                        ),
                        if (_comments.isNotEmpty) ...[
                          SizedBox(width: SizeConfig.w(7)),
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: SizeConfig.w(8),
                              vertical: SizeConfig.h(2),
                            ),
                            decoration: BoxDecoration(
                              color: palette.surface,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${_comments.length}',
                              style: AppFonts.label(
                                size: SizeConfig.sp(11),
                                weight: FontWeight.w700,
                                color: palette.textSecondary,
                              ),
                            ),
                          ),
                        ],
                        const Spacer(),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: Icon(
                            LucideIcons.x,
                            size: SizeConfig.r(18),
                            color: palette.textSecondary,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        widget.drop.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppFonts.body(
                          size: SizeConfig.sp(11.5),
                          color: palette.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: palette.border),

              // Comments stream (staggered one-by-one appearance)
              Expanded(
                child: _loading
                    ? Center(
                        child: SizedBox(
                          width: SizeConfig.r(24),
                          height: SizeConfig.r(24),
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: palette.accent,
                          ),
                        ),
                      )
                    : flatRows.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.messageSquare,
                                  size: SizeConfig.r(28),
                                  color: palette.textMuted,
                                ),
                                SizedBox(height: SizeConfig.h(10)),
                                Text(
                                  'No comments yet',
                                  style: AppFonts.display(
                                    size: SizeConfig.sp(14.5),
                                    weight: FontWeight.w700,
                                    color: palette.textPrimary,
                                  ),
                                ),
                                SizedBox(height: SizeConfig.h(4)),
                                Text(
                                  'Be the first to share your take.',
                                  style: AppFonts.body(
                                    size: SizeConfig.sp(12),
                                    color: palette.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView.builder(
                            controller: _scrollController,
                            padding: EdgeInsets.fromLTRB(
                              SizeConfig.w(16),
                              SizeConfig.h(12),
                              SizeConfig.w(16),
                              SizeConfig.h(14),
                            ),
                            itemCount: flatRows.length + (_hasMore ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index >= flatRows.length) {
                                return Padding(
                                  padding: EdgeInsets.only(top: SizeConfig.h(10)),
                                  child: Center(
                                    child: TextButton(
                                      onPressed: _loadingMore
                                          ? null
                                          : () => _loadComments(append: true),
                                      child: Text(
                                        _loadingMore
                                            ? 'Loading...'
                                            : 'Load more comments',
                                        style: AppFonts.label(
                                          size: SizeConfig.sp(12),
                                          weight: FontWeight.w700,
                                          color: palette.accent,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }

                              final (comment, isReply) = flatRows[index];
                              return _StaggeredCommentTile(
                                key: ValueKey<String>(comment.id),
                                index: index,
                                comment: comment,
                                isReply: isReply,
                                onReply: () => _startReply(comment),
                                onToggleLike: () => _toggleLike(comment),
                              );
                            },
                          ),
              ),

              // Reply chip + input bar
              Container(
                padding: EdgeInsets.fromLTRB(
                  SizeConfig.w(14),
                  SizeConfig.h(8),
                  SizeConfig.w(14),
                  SizeConfig.h(10),
                ),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: palette.border)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_replyingToName != null)
                      Container(
                        margin: EdgeInsets.only(bottom: SizeConfig.h(8)),
                        padding: EdgeInsets.symmetric(
                          horizontal: SizeConfig.w(12),
                          vertical: SizeConfig.h(6),
                        ),
                        decoration: BoxDecoration(
                          color: palette.accentSoft,
                          borderRadius: BorderRadius.circular(SizeConfig.r(12)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Replying to @$_replyingToName',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppFonts.label(
                                  size: SizeConfig.sp(11.5),
                                  weight: FontWeight.w700,
                                  color: palette.accent,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: () => setState(() {
                                _replyingToCommentId = null;
                                _replyingToName = null;
                              }),
                              child: Icon(
                                LucideIcons.x,
                                size: SizeConfig.r(14),
                                color: palette.accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _inputController,
                            focusNode: _focusNode,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _submit(),
                            maxLength: 400,
                            style: AppFonts.body(
                              size: SizeConfig.sp(13),
                              color: palette.textPrimary,
                            ),
                            decoration: InputDecoration(
                              counterText: '',
                              hintText: _replyingToName != null
                                  ? 'Reply to $_replyingToName...'
                                  : 'Add a comment...',
                              hintStyle: AppFonts.body(
                                size: SizeConfig.sp(13),
                                color: palette.textMuted,
                              ),
                              filled: true,
                              fillColor: palette.surface,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: SizeConfig.w(15),
                                vertical: SizeConfig.h(10),
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(999),
                                borderSide: BorderSide(color: palette.border),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(999),
                                borderSide: BorderSide(color: palette.border),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(999),
                                borderSide: BorderSide(color: palette.accent),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: SizeConfig.w(8)),
                        GestureDetector(
                          onTap: _submitting ? null : _submit,
                          child: Container(
                            width: SizeConfig.r(38),
                            height: SizeConfig.r(38),
                            decoration: BoxDecoration(
                              color: palette.accent,
                              shape: BoxShape.circle,
                            ),
                            child: _submitting
                                ? Padding(
                                    padding: EdgeInsets.all(SizeConfig.r(10)),
                                    child: const CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Icon(
                                    LucideIcons.send,
                                    size: SizeConfig.r(16),
                                    color: Colors.white,
                                  ),
                          ),
                        ),
                      ],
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

class _StaggeredCommentTile extends StatefulWidget {
  const _StaggeredCommentTile({
    super.key,
    required this.index,
    required this.comment,
    required this.isReply,
    required this.onReply,
    required this.onToggleLike,
  });

  final int index;
  final CommentItem comment;
  final bool isReply;
  final VoidCallback onReply;
  final VoidCallback onToggleLike;

  @override
  State<_StaggeredCommentTile> createState() => _StaggeredCommentTileState();
}

class _StaggeredCommentTileState extends State<_StaggeredCommentTile> {
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    final delayMs = (widget.index.clamp(0, 10)) * 45;
    Future.delayed(Duration(milliseconds: delayMs), () {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final comment = widget.comment;
    final initial = comment.author.displayName.isNotEmpty
        ? comment.author.displayName[0].toUpperCase()
        : 'M';

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 220),
      opacity: _visible ? 1 : 0,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        offset: _visible ? Offset.zero : const Offset(0, 0.08),
        child: Padding(
          padding: EdgeInsets.only(
            left: widget.isReply ? SizeConfig.w(34) : 0,
            bottom: SizeConfig.h(13),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: SizeConfig.r(widget.isReply ? 13 : 15),
                backgroundColor: palette.accentSoft,
                child: Text(
                  initial,
                  style: AppFonts.label(
                    size: SizeConfig.sp(widget.isReply ? 10.5 : 11.5),
                    weight: FontWeight.w800,
                    color: palette.accent,
                  ),
                ),
              ),
              SizedBox(width: SizeConfig.w(10)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            comment.author.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppFonts.label(
                              size: SizeConfig.sp(12),
                              weight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                        SizedBox(width: SizeConfig.w(6)),
                        Text(
                          comment.relativeTime,
                          style: AppFonts.label(
                            size: SizeConfig.sp(10.5),
                            color: palette.textMuted,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: SizeConfig.h(3)),
                    RichText(
                      text: TextSpan(
                        style: AppFonts.body(
                          size: SizeConfig.sp(13),
                          height: 1.42,
                          color: palette.textSecondary,
                        ),
                        children: [
                          if (comment.replyToName != null &&
                              comment.replyToName!.isNotEmpty)
                            TextSpan(
                              text: '@${comment.replyToName} ',
                              style: AppFonts.body(
                                size: SizeConfig.sp(13),
                                weight: FontWeight.w700,
                                color: palette.accent,
                              ),
                            ),
                          TextSpan(text: comment.content),
                        ],
                      ),
                    ),
                    SizedBox(height: SizeConfig.h(4)),
                    GestureDetector(
                      onTap: widget.onReply,
                      child: Text(
                        'Reply',
                        style: AppFonts.label(
                          size: SizeConfig.sp(11),
                          weight: FontWeight.w700,
                          color: palette.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: SizeConfig.w(8)),
              GestureDetector(
                onTap: widget.onToggleLike,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: SizeConfig.w(4),
                    vertical: SizeConfig.h(2),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        comment.likedByMe
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: SizeConfig.r(17),
                        color: comment.likedByMe
                            ? const Color(0xFFF43F5E)
                            : palette.textMuted,
                      ),
                      if (comment.likeCount > 0) ...[
                        SizedBox(height: SizeConfig.h(2)),
                        Text(
                          '${comment.likeCount}',
                          style: AppFonts.label(
                            size: SizeConfig.sp(10),
                            weight: FontWeight.w700,
                            color: comment.likedByMe
                                ? const Color(0xFFF43F5E)
                                : palette.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
