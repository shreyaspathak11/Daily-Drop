import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'package:daily_drop/core/theme/app_theme.dart';
import 'package:daily_drop/core/utils/size_config.dart';
import 'package:daily_drop/domain/entities/game_entity.dart';

class StoryWheelItem {
  const StoryWheelItem({
    required this.round,
    required this.wasMissed,
  });

  final GameRound round;
  final bool wasMissed;
}

/// Interactive 3D perspective rotatable Story Wheel of today's real headlines.
/// Missed stories are placed up front; spinning plays a tactile tick and tapping
/// "Read →" jumps straight to the story on Home.
class StoryWheel extends StatefulWidget {
  const StoryWheel({
    super.key,
    required this.items,
    this.onTick,
    this.onReadDrop,
  });

  final List<StoryWheelItem> items;
  final VoidCallback? onTick;
  final ValueChanged<String>? onReadDrop;

  @override
  State<StoryWheel> createState() => _StoryWheelState();
}

class _StoryWheelState extends State<StoryWheel> {
  late final PageController _pageController;
  late List<StoryWheelItem> _ordered;
  int _activeIndex = 0;

  @override
  void initState() {
    super.initState();
    _ordered = _sortItems(widget.items);
    _pageController = PageController(viewportFraction: 0.80);
  }

  @override
  void didUpdateWidget(covariant StoryWheel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items != widget.items) {
      _ordered = _sortItems(widget.items);
      if (_activeIndex >= _ordered.length && _ordered.isNotEmpty) {
        _activeIndex = 0;
      }
    }
  }

  List<StoryWheelItem> _sortItems(List<StoryWheelItem> raw) {
    final copy = List<StoryWheelItem>.from(raw);
    copy.sort((a, b) => (b.wasMissed ? 1 : 0).compareTo(a.wasMissed ? 1 : 0));
    return copy;
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _stepTo(int idx) {
    if (_ordered.isEmpty) return;
    final target = idx.clamp(0, _ordered.length - 1);
    if (target == _activeIndex) return;
    _pageController.animateToPage(
      target,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_ordered.isEmpty) return const SizedBox.shrink();

    final palette = context.palette;
    final isLight = palette.isLight;
    final isAmoled = palette.background == DailyDropColors.amoledBg;

    final cardColor = isLight
        ? Colors.white
        : isAmoled
            ? const Color(0xFF0C1018)
            : const Color(0xFF102242);
    final cardBorder = isLight
        ? const Color(0xFFBAE6FD)
        : const Color(0xFF38BDF8).withValues(alpha: 0.28);
    final subText = isLight
        ? const Color(0xFF64748B)
        : Colors.white.withValues(alpha: 0.6);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: SizeConfig.w(4)),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.rotateCw,
                    size: SizeConfig.r(13),
                    color: isLight
                        ? const Color(0xFF0369A1)
                        : const Color(0xFF67E8F9),
                  ),
                  SizedBox(width: SizeConfig.w(5)),
                  Text(
                    'Spin the Story Wheel',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: SizeConfig.sp(11.5),
                      fontWeight: FontWeight.w800,
                      color: isLight
                          ? const Color(0xFF0369A1)
                          : const Color(0xFFBAE6FD),
                    ),
                  ),
                ],
              ),
              Text(
                '${_activeIndex + 1} / ${_ordered.length}',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: SizeConfig.sp(10.5),
                  fontWeight: FontWeight.w700,
                  color: subText,
                ),
              ),
            ],
          ),
        ),
        SizeConfig.verticalSpacer(0.8),
        SizedBox(
          height: SizeConfig.h(168),
          child: PageView.builder(
            controller: _pageController,
            physics: const BouncingScrollPhysics(),
            itemCount: _ordered.length,
            onPageChanged: (idx) {
              setState(() => _activeIndex = idx);
              widget.onTick?.call();
            },
            itemBuilder: (context, idx) {
              final item = _ordered[idx];
              return AnimatedBuilder(
                animation: _pageController,
                builder: (context, child) {
                  double page = _activeIndex.toDouble();
                  if (_pageController.hasClients &&
                      _pageController.position.haveDimensions) {
                    page = _pageController.page ?? _activeIndex.toDouble();
                  }
                  final delta = (idx - page).clamp(-1.5, 1.5);
                  final scale = (1.0 - delta.abs() * 0.14).clamp(0.82, 1.0);
                  final opacity = (1.0 - delta.abs() * 0.35).clamp(0.45, 1.0);
                  final matrix = Matrix4.identity()
                    ..setEntry(3, 2, 0.0014)
                    ..rotateY(-delta * 0.36)
                    ..scaleByDouble(scale, scale, 1.0, 1.0);

                  return Opacity(
                    opacity: opacity,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: matrix,
                      child: child,
                    ),
                  );
                },
                child: Container(
                  margin: EdgeInsets.symmetric(
                    horizontal: SizeConfig.w(5),
                    vertical: SizeConfig.h(6),
                  ),
                  padding: EdgeInsets.all(SizeConfig.r(14)),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(SizeConfig.r(20)),
                    border: Border.all(color: cardBorder),
                    boxShadow: [
                      BoxShadow(
                        color: isLight
                            ? const Color(0xFF0EA5E9).withValues(alpha: 0.14)
                            : Colors.black.withValues(alpha: 0.45),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: SizeConfig.w(7),
                                  vertical: SizeConfig.h(2.5),
                                ),
                                decoration: BoxDecoration(
                                  color: item.wasMissed
                                      ? const Color(0xFFF59E0B).withValues(
                                          alpha: isLight ? 0.16 : 0.22,
                                        )
                                      : const Color(0xFF10B981).withValues(
                                          alpha: isLight ? 0.14 : 0.22,
                                        ),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  item.wasMissed
                                      ? 'MISSED HEADLINE'
                                      : 'CAUGHT · REAL',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: SizeConfig.sp(8.8),
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.4,
                                    color: item.wasMissed
                                        ? (isLight
                                            ? const Color(0xFFB45309)
                                            : const Color(0xFFFDE68A))
                                        : (isLight
                                            ? const Color(0xFF047857)
                                            : const Color(0xFF6EE7B7)),
                                  ),
                                ),
                              ),
                              Flexible(
                                child: Text(
                                  item.round.sourceTag,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: SizeConfig.sp(9.2),
                                    fontWeight: FontWeight.w700,
                                    color: subText,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          SizeConfig.verticalSpacer(0.7),
                          Text(
                            item.round.claim,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: SizeConfig.sp(12.6),
                              fontWeight: FontWeight.w800,
                              height: 1.32,
                              color: isLight
                                  ? const Color(0xFF0F172A)
                                  : Colors.white,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Swipe to spin',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: SizeConfig.sp(9.8),
                              fontWeight: FontWeight.w600,
                              color: subText,
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              Navigator.of(context).pop();
                              if (item.round.dropId != null &&
                                  widget.onReadDrop != null) {
                                widget.onReadDrop!(item.round.dropId!);
                              }
                            },
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: SizeConfig.w(12),
                                vertical: SizeConfig.h(6),
                              ),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF38BDF8),
                                    Color(0xFF22D3EE),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Read',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: SizeConfig.sp(11),
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF041426),
                                    ),
                                  ),
                                  SizedBox(width: SizeConfig.w(3)),
                                  Icon(
                                    LucideIcons.arrowRight,
                                    size: SizeConfig.r(12),
                                    color: const Color(0xFF041426),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (_ordered.length > 1) ...[
          SizeConfig.verticalSpacer(0.5),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _WheelArrowButton(
                icon: LucideIcons.chevronLeft,
                isLight: isLight,
                onTap: () => _stepTo(_activeIndex - 1),
              ),
              SizedBox(width: SizeConfig.w(10)),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(_ordered.length, (i) {
                  final active = i == _activeIndex;
                  final missed = _ordered[i].wasMissed;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: EdgeInsets.symmetric(horizontal: SizeConfig.w(2.5)),
                    height: SizeConfig.h(5),
                    width: active ? SizeConfig.w(18) : SizeConfig.w(5.5),
                    decoration: BoxDecoration(
                      color: active
                          ? const Color(0xFF38BDF8)
                          : missed
                              ? const Color(0xFFF59E0B).withValues(alpha: 0.6)
                              : (isLight
                                  ? const Color(0xFFCBD5E1)
                                  : Colors.white.withValues(alpha: 0.25)),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  );
                }),
              ),
              SizedBox(width: SizeConfig.w(10)),
              _WheelArrowButton(
                icon: LucideIcons.chevronRight,
                isLight: isLight,
                onTap: () => _stepTo(_activeIndex + 1),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _WheelArrowButton extends StatelessWidget {
  const _WheelArrowButton({
    required this.icon,
    required this.isLight,
    required this.onTap,
  });

  final IconData icon;
  final bool isLight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: SizeConfig.r(26),
        height: SizeConfig.r(26),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isLight
              ? Colors.white
              : Colors.white.withValues(alpha: 0.10),
          border: Border.all(
            color: isLight
                ? const Color(0xFFBAE6FD)
                : Colors.white.withValues(alpha: 0.16),
          ),
        ),
        child: Icon(
          icon,
          size: SizeConfig.r(14),
          color: isLight ? const Color(0xFF334155) : Colors.white,
        ),
      ),
    );
  }
}

