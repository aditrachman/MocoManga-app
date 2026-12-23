import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'models/manga.dart';
import 'services/progress_store.dart';
import 'theme.dart';
import 'widgets/manga_ui.dart';

enum _ReaderMode { paged, scroll }

/// Pembaca halaman manga: mendukung mode geser halaman (horizontal) dan
/// mode gulir vertikal (long-strip), zoom cubit, scrubber halaman, serta
/// kontrol keyboard (panah kiri/kanan & Escape).
class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    super.key,
    required this.manga,
    required this.chapter,
  });

  final MangaItem manga;
  final int chapter;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  late final PageController _pageController;
  late final ScrollController _scrollController;
  late final FocusNode _focusNode;

  late int _chapter;
  int _page = 1;
  _ReaderMode _mode = _ReaderMode.paged;
  bool _showHud = true;
  late bool _darkCanvas;
  bool _initializedCanvas = false;

  Chapter? _chapterOf(int number) {
    for (final c in widget.manga.chapters) {
      if (c.number == number) return c;
    }
    return null;
  }

  List<String> get _images => _chapterOf(_chapter)?.images ?? const [];

  @override
  void initState() {
    super.initState();
    _chapter = widget.chapter;
    _pageController = PageController();
    _scrollController = ScrollController()..addListener(_onScrollUpdate);
    _focusNode = FocusNode();
    _restore();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedCanvas) {
      _darkCanvas = MangaPalette.of(context).isDark;
      _initializedCanvas = true;
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _scrollController
      ..removeListener(_onScrollUpdate)
      ..dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _restore() async {
    final progress = await ProgressStore.load();
    final entry = progress[widget.manga.id];
    final total = _images.length;
    if (entry != null &&
        entry['chapter'] == _chapter &&
        total > 0 &&
        mounted) {
      final page = (entry['page'] ?? 1).clamp(1, total);
      setState(() => _page = page);
      if (page > 1) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_pageController.hasClients) {
            _pageController.jumpToPage(page - 1);
          }
        });
      }
    }
    _save();
  }

  Future<void> _save() async {
    if (_images.isEmpty) return;
    await ProgressStore.save(widget.manga.id, _chapter, _page);
  }

  void _onPageChanged(int pageIndex) {
    final next = pageIndex + 1;
    if (_page == next) return;
    setState(() => _page = next);
    _save();
  }

  void _onScrollUpdate() {
    if (_mode != _ReaderMode.scroll || !_scrollController.hasClients) return;
    final total = _images.length;
    if (total <= 1) return;
    final maxExtent = _scrollController.position.maxScrollExtent;
    if (maxExtent <= 0) return;
    final ratio = (_scrollController.offset / maxExtent).clamp(0.0, 1.0);
    final est = (ratio * (total - 1)).round() + 1;
    if (est != _page && est >= 1 && est <= total) {
      setState(() => _page = est);
      _save();
    }
  }

  void _jumpToPage(int targetPage) {
    final total = _images.length;
    if (total == 0) return;
    final clamped = targetPage.clamp(1, total);
    setState(() => _page = clamped);
    _save();
    if (_mode == _ReaderMode.paged) {
      if (_pageController.hasClients) {
        _pageController.jumpToPage(clamped - 1);
      }
    } else if (_scrollController.hasClients && total > 1) {
      final maxExtent = _scrollController.position.maxScrollExtent;
      final targetOffset = ((clamped - 1) / (total - 1)) * maxExtent;
      _scrollController.jumpTo(targetOffset);
    }
  }

  void _switchMode(_ReaderMode next) {
    if (_mode == next) return;
    final savedPage = _page;
    setState(() => _mode = next);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _jumpToPage(savedPage);
    });
  }

  void _goChapter(int chapter) {
    setState(() {
      _chapter = chapter;
      _page = 1;
    });
    if (_pageController.hasClients) _pageController.jumpToPage(0);
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    _save();
  }

  void _handlePagedTap(TapUpDetails details, double width) {
    final dx = details.localPosition.dx;
    if (dx < width * 0.25) {
      if (_page > 1) _jumpToPage(_page - 1);
    } else if (dx > width * 0.75) {
      if (_page < _images.length) _jumpToPage(_page + 1);
    } else {
      setState(() => _showHud = !_showHud);
    }
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      if (!_showHud) {
        setState(() => _showHud = true);
      } else {
        Navigator.of(context).maybePop();
      }
      return KeyEventResult.handled;
    }
    if (_mode == _ReaderMode.paged) {
      if (key == LogicalKeyboardKey.arrowRight ||
          key == LogicalKeyboardKey.pageDown) {
        if (_page < _images.length) _jumpToPage(_page + 1);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowLeft ||
          key == LogicalKeyboardKey.pageUp) {
        if (_page > 1) _jumpToPage(_page - 1);
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final images = _images;
    final numbers = widget.manga.chapters.map((c) => c.number).toList();
    final index = numbers.indexOf(_chapter);
    final hasPrev = index > 0;
    final hasNext = index >= 0 && index < numbers.length - 1;

    final canvasBg =
        _darkCanvas ? const Color(0xFF0E0D0C) : MangaPalette.light.screen;
    final hudBg =
        _darkCanvas ? const Color(0xFF1A1816) : MangaPalette.light.paper;
    final hudInk =
        _darkCanvas ? const Color(0xFFF4EFE6) : MangaPalette.light.ink;
    final hudMuted =
        _darkCanvas ? const Color(0xFFADA397) : MangaPalette.light.muted;
    final hudBorder =
        _darkCanvas ? const Color(0xFF3A3530) : MangaPalette.light.border;
    final accent =
        _darkCanvas ? MangaPalette.dark.accent : MangaPalette.light.accent;

    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final hudDuration =
        disableAnim ? Duration.zero : const Duration(milliseconds: 180);

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKey,
      child: Scaffold(
        backgroundColor: canvasBg,
        body: Stack(
          children: [
            // Kanvas baca utama
            Positioned.fill(
              child: images.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: const StateNoticePanel(
                            icon: Icons.collections_outlined,
                            title: 'Bab ini belum memiliki gambar',
                            message:
                                'Admin bisa menambahkan link gambar melalui halaman detail manga.',
                          ),
                        ),
                      ),
                    )
                  : _mode == _ReaderMode.paged
                      ? LayoutBuilder(
                          builder: (context, constraints) {
                            return GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onTapUp: (d) =>
                                  _handlePagedTap(d, constraints.maxWidth),
                              child: PageView.builder(
                                controller: _pageController,
                                itemCount: images.length,
                                onPageChanged: _onPageChanged,
                                itemBuilder: (context, i) => _MangaPage(
                                  url: images[i],
                                  page: i + 1,
                                  darkCanvas: _darkCanvas,
                                  allowZoom: true,
                                ),
                              ),
                            );
                          },
                        )
                      : GestureDetector(
                          onTap: () => setState(() => _showHud = !_showHud),
                          child: ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.symmetric(vertical: 72),
                            itemCount: images.length,
                            itemBuilder: (context, i) => Center(
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 820),
                                child: _MangaPage(
                                  url: images[i],
                                  page: i + 1,
                                  darkCanvas: _darkCanvas,
                                  allowZoom: false,
                                  isVerticalStrip: true,
                                ),
                              ),
                            ),
                          ),
                        ),
            ),

            // Top HUD Bar
            AnimatedPositioned(
              duration: hudDuration,
              curve: Curves.easeOut,
              top: _showHud ? 0 : -110,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Container(
                  decoration: BoxDecoration(
                    color: hudBg,
                    border: Border(
                      bottom: BorderSide(color: hudBorder, width: 1.5),
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Kembali',
                        color: hudInk,
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.manga.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'RocknRollOne',
                                fontSize: 14,
                                color: hudInk,
                              ),
                            ),
                            Text(
                              'Bab $_chapter · ${images.length} halaman',
                              style: TextStyle(fontSize: 11, color: hudMuted),
                            ),
                          ],
                        ),
                      ),
                      // Toggle Mode Geser / Gulir
                      Tooltip(
                        message: _mode == _ReaderMode.paged
                            ? 'Ganti ke mode gulir vertikal'
                            : 'Ganti ke mode geser halaman',
                        child: OutlinedButton.icon(
                          onPressed: () => _switchMode(
                            _mode == _ReaderMode.paged
                                ? _ReaderMode.scroll
                                : _ReaderMode.paged,
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: hudInk,
                            side: BorderSide(color: hudBorder, width: 1.5),
                            minimumSize: const Size(44, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          icon: Icon(
                            _mode == _ReaderMode.paged
                                ? Icons.view_day_outlined
                                : Icons.auto_stories_outlined,
                            size: 16,
                          ),
                          label: Text(
                            _mode == _ReaderMode.paged ? 'Geser' : 'Gulir',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: _darkCanvas
                            ? 'Latar kertas terang'
                            : 'Latar baca gelap',
                        color: hudInk,
                        onPressed: () =>
                            setState(() => _darkCanvas = !_darkCanvas),
                        icon: Icon(
                          _darkCanvas
                              ? Icons.wb_sunny_outlined
                              : Icons.dark_mode_outlined,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Bottom HUD Bar (scrubber + navigasi bab)
            if (images.isNotEmpty)
              AnimatedPositioned(
                duration: hudDuration,
                curve: Curves.easeOut,
                bottom: _showHud ? 0 : -140,
                left: 0,
                right: 0,
                child: Container(
                  decoration: BoxDecoration(
                    color: hudBg,
                    border: Border(
                      top: BorderSide(color: hudBorder, width: 1.5),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (images.length > 1)
                            Row(
                              children: [
                                Text(
                                  'Hal $_page',
                                  style: TextStyle(
                                    fontFamily: 'RocknRollOne',
                                    fontSize: 12,
                                    color: hudInk,
                                  ),
                                ),
                                Expanded(
                                  child: SliderTheme(
                                    data: SliderTheme.of(context).copyWith(
                                      activeTrackColor: accent,
                                      inactiveTrackColor:
                                          hudBorder.withValues(alpha: 0.45),
                                      thumbColor: accent,
                                      overlayColor:
                                          accent.withValues(alpha: 0.16),
                                      trackHeight: 4,
                                    ),
                                    child: Slider(
                                      min: 1,
                                      max: images.length.toDouble(),
                                      divisions: images.length - 1,
                                      value: _page
                                          .clamp(1, images.length)
                                          .toDouble(),
                                      onChanged: (v) =>
                                          _jumpToPage(v.round()),
                                    ),
                                  ),
                                ),
                                Text(
                                  '${images.length}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: hudMuted,
                                  ),
                                ),
                              ],
                            ),
                          Row(
                            children: [
                              OutlinedButton.icon(
                                onPressed: hasPrev
                                    ? () => _goChapter(numbers[index - 1])
                                    : null,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: hudInk,
                                  disabledForegroundColor:
                                      hudMuted.withValues(alpha: 0.45),
                                  side: BorderSide(
                                    color: hasPrev
                                        ? hudBorder
                                        : hudBorder.withValues(alpha: 0.3),
                                    width: 1.5,
                                  ),
                                  minimumSize: const Size(44, 42),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                ),
                                icon: const Icon(Icons.skip_previous_rounded),
                                label: const Text('Bab Sblm'),
                              ),
                              Expanded(
                                child: Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: hudInk,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                    child: Text(
                                      'HAL $_page / ${images.length}',
                                      style: TextStyle(
                                        fontFamily: 'RocknRollOne',
                                        fontSize: 12,
                                        color: hudBg,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: hasNext
                                    ? () => _goChapter(numbers[index + 1])
                                    : null,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: hudInk,
                                  disabledForegroundColor:
                                      hudMuted.withValues(alpha: 0.45),
                                  side: BorderSide(
                                    color: hasNext
                                        ? hudBorder
                                        : hudBorder.withValues(alpha: 0.3),
                                    width: 1.5,
                                  ),
                                  minimumSize: const Size(44, 42),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                ),
                                icon: const Icon(Icons.skip_next_rounded),
                                label: const Text('Bab Brkt'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Satu halaman manga: gambar CDN dengan indikator progress, zoom opsional,
/// dan tombol muat ulang jika gagal.
class _MangaPage extends StatefulWidget {
  const _MangaPage({
    required this.url,
    required this.page,
    required this.darkCanvas,
    required this.allowZoom,
    this.isVerticalStrip = false,
  });

  final String url;
  final int page;
  final bool darkCanvas;
  final bool allowZoom;
  final bool isVerticalStrip;

  @override
  State<_MangaPage> createState() => _MangaPageState();
}

class _MangaPageState extends State<_MangaPage> {
  int _retryCount = 0;

  @override
  Widget build(BuildContext context) {
    final bg = widget.darkCanvas
        ? const Color(0xFF171514)
        : MangaPalette.light.paper;
    final fg = widget.darkCanvas
        ? const Color(0xFFF4EFE6)
        : MangaPalette.light.ink;
    final muted = widget.darkCanvas
        ? const Color(0xFFADA397)
        : MangaPalette.light.muted;

    final image = Image.network(
      widget.url,
      key: ValueKey('${widget.url}#$_retryCount'),
      fit: widget.isVerticalStrip ? BoxFit.fitWidth : BoxFit.contain,
      width: double.infinity,
      height: widget.isVerticalStrip ? null : double.infinity,
      // CDN manga tidak mengirim header CORS, jadi di web pakai <img> HTML.
      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        final total = progress.expectedTotalBytes;
        final ratio =
            total != null && total > 0 ? progress.cumulativeBytesLoaded / total : null;
        return Container(
          height: widget.isVerticalStrip ? 380 : null,
          color: bg,
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(value: ratio, color: fg),
              const SizedBox(height: 10),
              Text(
                'Memuat halaman ${widget.page}...',
                style: TextStyle(fontSize: 12, color: muted),
              ),
            ],
          ),
        );
      },
      errorBuilder: (context, error, stack) => Container(
        height: widget.isVerticalStrip ? 260 : null,
        color: bg,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.broken_image_outlined, color: muted, size: 38),
            const SizedBox(height: 10),
            Text(
              'Halaman ${widget.page} gagal dimuat.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'RocknRollOne',
                fontSize: 14,
                color: fg,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Periksa koneksi internet atau link gambar bab ini.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: muted),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () => setState(() => _retryCount++),
              style: OutlinedButton.styleFrom(
                foregroundColor: fg,
                side: BorderSide(color: muted, width: 1.5),
                minimumSize: const Size(120, 42),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Muat Ulang'),
            ),
          ],
        ),
      ),
    );

    if (widget.isVerticalStrip) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: image,
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: widget.allowZoom
          ? InteractiveViewer(
              minScale: 1.0,
              maxScale: 3.5,
              child: image,
            )
          : image,
    );
  }
}
