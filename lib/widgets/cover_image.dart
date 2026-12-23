import 'package:flutter/material.dart';

import '../theme.dart';
import 'manga_ui.dart';

/// Sampul dari URL, dengan placeholder screentone kalau kosong atau gagal.
/// Widget ini mengisi seluruh ruang yang diberikan induknya.
class CoverImage extends StatelessWidget {
  const CoverImage({super.key, required this.url, required this.title});

  final String url;
  final String title;

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    if (url.isEmpty) return _CoverPlaceholder(title: title);
    return Image.network(
      url,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return ColoredBox(
          color: p.paperAlt,
          child: Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: p.ink,
              ),
            ),
          ),
        );
      },
      errorBuilder: (context, error, stack) => _CoverPlaceholder(title: title),
    );
  }
}

class _CoverPlaceholder extends StatelessWidget {
  const _CoverPlaceholder({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    return ColoredBox(
      color: p.paperAlt,
      child: HalftoneBackground(
        gap: 12,
        radius: 2.1,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: p.paper.withValues(alpha: 0.92),
                border: Border.all(color: p.border, width: 1.2),
              ),
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'RocknRollOne',
                  fontSize: 12,
                  height: 1.3,
                  color: p.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
