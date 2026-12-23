import 'package:flutter/material.dart';

import 'models/manga.dart';
import 'reader_screen.dart';
import 'services/auth_service.dart';
import 'services/bulk_urls.dart';
import 'services/catalog.dart';
import 'services/progress_store.dart';
import 'theme.dart';
import 'widgets/cover_image.dart';
import 'widgets/manga_ui.dart';

class DetailScreen extends StatefulWidget {
  const DetailScreen({super.key, required this.mangaId});

  final String mangaId;

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  Map<String, int>? _progress;
  bool _newestFirst = true;
  bool _synopsisExpanded = false;

  bool get _admin => isAdmin(AuthService.currentEmail);

  @override
  void initState() {
    super.initState();
    _loadProgress();
  }

  Future<void> _loadProgress() async {
    final all = await ProgressStore.load();
    if (mounted) setState(() => _progress = all[widget.mangaId]);
  }

  Future<void> _openReader(MangaItem manga, int chapter) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReaderScreen(manga: manga, chapter: chapter),
      ),
    );
    _loadProgress();
  }

  Future<void> _addChapter(MangaItem m) async {
    final urls = await _askImages('Tambah Bab ${m.chapters.length + 1}', '');
    if (!mounted || urls == null) return;
    if (urls.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada URL gambar yang valid.')),
      );
      return;
    }
    try {
      final n = await CatalogService.addChapter(m.id, urls);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Bab $n ditambahkan (${urls.length} halaman).')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal menambah bab: $e')));
    }
  }

  Future<void> _editChapter(MangaItem m, Chapter c) async {
    final urls = await _askImages('Edit Bab ${c.number}', c.images.join('\n'));
    if (!mounted || urls == null) return;
    if (urls.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada URL gambar yang valid.')),
      );
      return;
    }
    try {
      await CatalogService.updateChapter(m.id, c.number, urls);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Bab ${c.number} diperbarui (${urls.length} halaman).'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal mengubah bab: $e')));
    }
  }

  /// Dialog tempel link gambar. Dipakai untuk tambah bab maupun edit bab.
  Future<List<String>?> _askImages(String title, String initial) {
    final controller = TextEditingController(text: initial);
    return showDialog<List<String>>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: TextField(
            controller: controller,
            maxLines: 8,
            decoration: const InputDecoration(
              labelText: 'Daftar URL Halaman',
              hintText: 'Tempel link gambar, satu per baris.\n'
                  'Contoh:\nhttps://img.komiku.org/.../1.jpg\n'
                  'https://img.komiku.org/.../2.jpg',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.pop(ctx, parseBulkImageUrls(controller.text)),
            style: ElevatedButton.styleFrom(minimumSize: const Size(96, 44)),
            child: const Text('SIMPAN'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Seri'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.5),
          child: Container(height: 1.5, color: p.border.withValues(alpha: 0.25)),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 8),
            child: ThemeToggleButton(),
          ),
        ],
      ),
      body: StreamBuilder<MangaItem?>(
        stream: CatalogService.watchOne(widget.mangaId),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: StateNoticePanel(
                    icon: Icons.error_outline,
                    title: 'Gagal memuat detail',
                    message: '${snapshot.error}',
                    isError: true,
                  ),
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return Center(
              child: CircularProgressIndicator(color: p.ink),
            );
          }
          final m = snapshot.data;
          if (m == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: const StateNoticePanel(
                    icon: Icons.menu_book_outlined,
                    title: 'Manga tidak ditemukan',
                    message: 'Manga ini mungkin sudah dihapus dari katalog.',
                  ),
                ),
              ),
            );
          }
          return _DetailBody(
            manga: m,
            progress: _progress,
            admin: _admin,
            newestFirst: _newestFirst,
            synopsisExpanded: _synopsisExpanded,
            onToggleSort: () => setState(() => _newestFirst = !_newestFirst),
            onToggleSynopsis: () =>
                setState(() => _synopsisExpanded = !_synopsisExpanded),
            onStartOrResume: (chapterNum) => _openReader(m, chapterNum),
            onAddChapter: () => _addChapter(m),
            onEditChapter: (c) => _editChapter(m, c),
          );
        },
      ),
    );
  }
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({
    required this.manga,
    required this.progress,
    required this.admin,
    required this.newestFirst,
    required this.synopsisExpanded,
    required this.onToggleSort,
    required this.onToggleSynopsis,
    required this.onStartOrResume,
    required this.onAddChapter,
    required this.onEditChapter,
  });

  final MangaItem manga;
  final Map<String, int>? progress;
  final bool admin;
  final bool newestFirst;
  final bool synopsisExpanded;
  final VoidCallback onToggleSort;
  final VoidCallback onToggleSynopsis;
  final ValueChanged<int> onStartOrResume;
  final VoidCallback onAddChapter;
  final void Function(Chapter) onEditChapter;

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    final isWide = MediaQuery.sizeOf(context).width >= 680;
    final chapters =
        newestFirst ? manga.chapters.reversed.toList() : manga.chapters;

    final genreTags = manga.genres
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final savedChap = progress?['chapter'];
    final savedPage = progress?['page'];
    final hasValidSavedChap = savedChap != null &&
        manga.chapters.any((c) => c.number == savedChap);
    final primaryTargetChapter = hasValidSavedChap
        ? savedChap
        : (manga.chapters.isNotEmpty ? manga.chapters.first.number : null);

    final primaryButtonLabel = hasValidSavedChap
        ? 'LANJUT BAB $savedChap${savedPage != null ? ' · HAL $savedPage' : ''}'
        : (primaryTargetChapter != null
            ? 'MULAI BACA BAB $primaryTargetChapter'
            : 'BELUM ADA BAB');

    final isLongSynopsis = manga.synopsis.length > 220;

    return ListView(
      padding: const EdgeInsets.only(bottom: 36),
      children: [
        // Editorial Header dengan backdrop halftone
        Container(
          decoration: BoxDecoration(
            color: p.paperAlt,
            border: Border(
              bottom: BorderSide(color: p.border, width: 1.5),
            ),
          ),
          child: HalftoneBackground(
            gap: 15,
            radius: 2.3,
            fadeRight: true,
            dotColor: p.accent.withValues(alpha: p.isDark ? 0.22 : 0.14),
            child: Padding(
              padding: EdgeInsets.all(isWide ? 24 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: isWide ? 180 : 124,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: p.border, width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: p.shadow,
                              offset: const Offset(5, 5),
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: AspectRatio(
                          aspectRatio: 3 / 4,
                          child: CoverImage(
                            url: manga.coverUrl,
                            title: manga.title,
                          ),
                        ),
                      ),
                      SizedBox(width: isWide ? 24 : 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            StampBadge(
                              label: manga.chapters.isEmpty
                                  ? 'BELUM TERBIT'
                                  : '${manga.chapters.length} BAB TERSEDIA',
                              inverted: true,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              manga.title,
                              style: TextStyle(
                                fontFamily: 'RocknRollOne',
                                fontSize: isWide ? 26 : 20,
                                height: 1.15,
                                color: p.ink,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Karya ${manga.author}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: p.muted,
                              ),
                            ),
                            if (genreTags.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: genreTags
                                    .map((g) => StampBadge(label: g))
                                    .toList(),
                              ),
                            ],
                            if (isWide) ...[
                              const SizedBox(height: 18),
                              ElevatedButton.icon(
                                onPressed: primaryTargetChapter != null
                                    ? () => onStartOrResume(primaryTargetChapter)
                                    : null,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: p.accent,
                                  foregroundColor: p.onAccent,
                                  side: BorderSide(color: p.border, width: 1.5),
                                  minimumSize: const Size(220, 48),
                                ),
                                icon: Icon(
                                  hasValidSavedChap
                                      ? Icons.play_arrow_rounded
                                      : Icons.menu_book_rounded,
                                ),
                                label: Text(primaryButtonLabel),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (!isWide) ...[
                    const SizedBox(height: 18),
                    ElevatedButton.icon(
                      onPressed: primaryTargetChapter != null
                          ? () => onStartOrResume(primaryTargetChapter)
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: p.accent,
                        foregroundColor: p.onAccent,
                        side: BorderSide(color: p.border, width: 1.5),
                      ),
                      icon: Icon(
                        hasValidSavedChap
                            ? Icons.play_arrow_rounded
                            : Icons.menu_book_rounded,
                      ),
                      label: Text(primaryButtonLabel),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),

        // Sinopsis
        if (manga.synopsis.isNotEmpty) ...[
          const SizedBox(height: 24),
          const SectionHeading(title: 'SINOPSIS'),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: InkPanel(
              color: p.paperAlt,
              shadowOffset: const Offset(3, 3),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    manga.synopsis,
                    maxLines: (isLongSynopsis && !synopsisExpanded) ? 4 : null,
                    overflow: (isLongSynopsis && !synopsisExpanded)
                        ? TextOverflow.ellipsis
                        : null,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.55,
                      color: p.ink,
                    ),
                  ),
                  if (isLongSynopsis) ...[
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: onToggleSynopsis,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        minimumSize: const Size(44, 36),
                      ),
                      child: Text(
                        synopsisExpanded ? 'Tampilkan ringkas' : 'Baca selengkapnya',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],

        // Daftar Bab
        const SizedBox(height: 26),
        SectionHeading(
          title: 'DAFTAR BAB',
          subtitle: manga.chapters.isEmpty
              ? 'Belum ada bab'
              : '${manga.chapters.length} bab',
          trailing: manga.chapters.length > 1
              ? OutlinedButton.icon(
                  onPressed: onToggleSort,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(44, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  icon: const Icon(Icons.swap_vert, size: 18),
                  label: Text(newestFirst ? 'Terbaru' : 'Bab 1'),
                )
              : null,
        ),

        if (admin) ...[
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: OutlinedButton.icon(
              onPressed: onAddChapter,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: const Text('TAMBAH BAB BARU'),
              style: OutlinedButton.styleFrom(
                backgroundColor: p.paperAlt,
              ),
            ),
          ),
        ],

        const SizedBox(height: 14),
        if (chapters.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: StateNoticePanel(
              icon: Icons.collections_bookmark_outlined,
              title: 'Belum ada bab yang ditambahkan',
              message: admin
                  ? 'Gunakan tombol "Tambah Bab Baru" di atas untuk menempel URL gambar halaman.'
                  : 'Admin belum mengunggah bab untuk judul ini.',
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: chapters
                  .map(
                    (c) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _ChapterTile(
                        chapter: c,
                        currentReadingPage:
                            (savedChap == c.number) ? savedPage : null,
                        onTap: () => onStartOrResume(c.number),
                        onEdit: admin ? () => onEditChapter(c) : null,
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
      ],
    );
  }
}

class _ChapterTile extends StatelessWidget {
  const _ChapterTile({
    required this.chapter,
    required this.onTap,
    this.currentReadingPage,
    this.onEdit,
  });

  final Chapter chapter;
  final int? currentReadingPage;
  final VoidCallback onTap;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    final isCurrent = currentReadingPage != null;

    return InkPanel(
      color: isCurrent ? p.paperAlt : p.paper,
      shadowOffset: const Offset(2.5, 2.5),
      borderWidth: isCurrent ? 2 : 1.5,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(5),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isCurrent ? p.accent : p.ink,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: p.border, width: 1.2),
                ),
                alignment: Alignment.center,
                child: Text(
                  '${chapter.number}',
                  style: TextStyle(
                    fontFamily: 'RocknRollOne',
                    fontSize: 15,
                    color: isCurrent ? p.onAccent : p.paper,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Bab ${chapter.number}',
                          style: TextStyle(
                            fontFamily: 'RocknRollOne',
                            fontSize: 14,
                            color: p.ink,
                          ),
                        ),
                        if (isCurrent) ...[
                          const SizedBox(width: 8),
                          StampBadge(
                            label: 'HAL $currentReadingPage',
                            accent: true,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${chapter.images.length} halaman',
                      style: TextStyle(fontSize: 12, color: p.muted),
                    ),
                  ],
                ),
              ),
              if (onEdit != null)
                IconButton(
                  onPressed: onEdit,
                  icon: Icon(Icons.edit_outlined, color: p.ink),
                  tooltip: 'Edit link gambar bab ini',
                ),
              Icon(Icons.chevron_right_rounded, color: p.muted),
            ],
          ),
        ),
      ),
    );
  }
}
