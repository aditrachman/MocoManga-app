import 'package:flutter/material.dart';

import '../theme.dart';

/// Pola titik screentone halftone: motif cetak manga untuk latar aksen & placeholder.
class HalftoneBackground extends StatelessWidget {
  const HalftoneBackground({
    super.key,
    required this.child,
    this.dotColor,
    this.gap = 14,
    this.radius = 2.4,
    this.fadeRight = false,
  });

  final Widget child;
  final Color? dotColor;
  final double gap;
  final double radius;
  final bool fadeRight;

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    return ClipRect(
      child: CustomPaint(
        painter: _HalftonePainter(
          color: dotColor ?? p.ink.withValues(alpha: p.isDark ? 0.14 : 0.11),
          gap: gap,
          radius: radius,
          fadeRight: fadeRight,
        ),
        child: child,
      ),
    );
  }
}

class _HalftonePainter extends CustomPainter {
  const _HalftonePainter({
    required this.color,
    required this.gap,
    required this.radius,
    required this.fadeRight,
  });

  final Color color;
  final double gap;
  final double radius;
  final bool fadeRight;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (double y = gap / 2; y < size.height; y += gap) {
      final row = (y / gap).floor();
      final offset = row.isEven ? 0.0 : gap / 2;
      for (double x = (gap / 2) + offset; x < size.width; x += gap) {
        final r = fadeRight
            ? radius * (1.0 - (x / size.width) * 0.65).clamp(0.25, 1.0)
            : radius;
        canvas.drawCircle(Offset(x, y), r, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HalftonePainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.gap != gap ||
      oldDelegate.radius != radius ||
      oldDelegate.fadeRight != fadeRight;
}

/// Panel berbingkai tinta dengan bayangan cetak offset tajam (tanpa blur AI).
class InkPanel extends StatelessWidget {
  const InkPanel({
    super.key,
    required this.child,
    this.color,
    this.padding,
    this.radius = 6,
    this.borderWidth = 1.5,
    this.shadowOffset = const Offset(4, 4),
    this.hasShadow = true,
  });

  final Widget child;
  final Color? color;
  final EdgeInsetsGeometry? padding;
  final double radius;
  final double borderWidth;
  final Offset shadowOffset;
  final bool hasShadow;

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? p.paperAlt,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: p.border, width: borderWidth),
        boxShadow: hasShadow
            ? [
                BoxShadow(
                  color: p.shadow,
                  offset: shadowOffset,
                  blurRadius: 0,
                ),
              ]
            : null,
      ),
      child: child,
    );
  }
}

/// Stempel label editorial bertepi tegas untuk penanda edisi, jumlah bab, atau status.
class StampBadge extends StatelessWidget {
  const StampBadge({
    super.key,
    required this.label,
    this.accent = false,
    this.inverted = false,
  });

  final String label;
  final bool accent;
  final bool inverted;

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    final bg = accent
        ? p.accent
        : inverted
            ? p.ink
            : p.paperAlt;
    final fg = accent
        ? p.onAccent
        : inverted
            ? p.paper
            : p.ink;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(
          color: accent ? p.accentDark : p.border,
          width: 1.2,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'RocknRollOne',
          fontSize: 11,
          letterSpacing: 0.4,
          color: fg,
        ),
      ),
    );
  }
}

/// Header bagian editorial dengan nomor/subjudul, garis tinta, dan balok aksen merah.
class SectionHeading extends StatelessWidget {
  const SectionHeading({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(width: 6, height: 22, color: p.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: 'RocknRollOne',
                        fontSize: 18,
                        height: 1.1,
                        color: p.ink,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: TextStyle(fontSize: 12, color: p.muted),
                      ),
                    ],
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 10),
          Container(height: 1.5, color: p.border.withValues(alpha: 0.25)),
        ],
      ),
    );
  }
}

/// Panel seragam untuk state kosong, memuat, atau error yang informatif.
class StateNoticePanel extends StatelessWidget {
  const StateNoticePanel({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.isError = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    return InkPanel(
      color: p.paperAlt,
      shadowOffset: const Offset(3, 3),
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: isError ? p.accent : p.screen,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: p.border, width: 1.5),
            ),
            child: Icon(
              icon,
              size: 22,
              color: isError ? p.onAccent : p.ink,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'RocknRollOne',
                    fontSize: 14,
                    color: isError ? p.accentDark : p.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: TextStyle(fontSize: 13, height: 1.45, color: p.muted),
                ),
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: onAction,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    child: Text(actionLabel!),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tombol ganti mode terang/gelap yang konsisten di header aplikasi.
class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key});

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    return IconButton(
      tooltip: p.isDark ? 'Mode kertas terang' : 'Mode edisi malam',
      onPressed: () => ThemeController.instance.toggle(),
      icon: AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
        child: Icon(
          p.isDark ? Icons.wb_sunny_outlined : Icons.dark_mode_outlined,
          key: ValueKey(p.isDark),
        ),
      ),
    );
  }
}
