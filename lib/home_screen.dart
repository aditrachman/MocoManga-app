import 'package:flutter/material.dart';

import 'admin_search_screen.dart';
import 'detail_screen.dart';
import 'models/manga.dart';
import 'reader_screen.dart';
import 'services/auth_service.dart';
import 'services/catalog.dart';
import 'services/progress_store.dart';
import 'theme.dart';
import 'widgets/cover_image.dart';
import 'widgets/manga_ui.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, Map<String, int>> _progress = {};
  final _search = TextEditingController();
  String _query = '';
  String? _selectedGenre;

  @override
  void initState() {
    super.initState();
    _refreshProgress();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _refreshProgress() async {
    final p = await ProgressStore.load();
    if (mounted) setState(() => _progress = p);
  }

  Future<void> _openDetail(String id) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => DetailScreen(mangaId: id)),
    );
    _refreshProgress();
  }

  Future<void> _openReader(MangaItem manga, int chapter) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReaderScreen(manga: manga, chapter: chapter),
      ),
    );
    _refreshProgress();
  }

  List<String> _extractGenres(List<MangaItem> items) {
    final seen = <String>{};
    for (final m in items) {
      for (final raw in m.genres.split(',')) {
        final g = raw.trim();
        if (g.isNotEmpty) seen.add(g);
      }
    }
    final sorted = seen.toList()..sort();
    return sorted;
  }

  bool _matchesGenre(MangaItem m, String? genre) {
    if (genre == null) return true;
    return m.genres
        .split(',')
        .map((e) => e.trim().toLowerCase())
        .contains(genre.toLowerCase());
  }

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    final admin = isAdmin(AuthService.currentEmail);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: p.ink,
                borderRadius: BorderRadius.circular(4),
                boxShadow: [
                  BoxShadow(color: p.accent, offset: const Offset(2.5, 2.5)),
                ],
              ),
              alignment: Alignment.center,
              child: Text(
                'M',
                style: TextStyle(
                  fontFamily: 'RocknRollOne',
                  fontSize: 16,
                  color: p.paper,
                ),
              ),
            ),
            const SizedBox(width: 12),
            const Text('MOCOMANGA'),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.5),
          child: Container(height: 1.5, color: p.border.withValues(alpha: 0.25)),
        ),
        actions: [
          const ThemeToggleButton(),
          if (admin)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: IconButton(
                tooltip: 'Tambah manga dari AniList',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AdminSearchScreen()),
                ),
                icon: const Icon(Icons.add_box_outlined),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              tooltip: 'Keluar akun',
              onPressed: () => _confirmSignOut(context),
              icon: const Icon(Icons.logout_rounded),
            ),
          ),
        ],
      ),
      body: StreamBuilder<List<MangaItem>>(
        stream: CatalogService.watch(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _CatalogError(error: '${snapshot.error}');
          }
          if (!snapshot.hasData) {
            return const _CatalogLoadingSkeleton();
          }

          final all = snapshot.data!;
          final genres = _extractGenres(all);
          final activeGenre =
              (_selectedGenre != null && genres.contains(_selectedGenre))
                  ? _selectedGenre
                  : null;
          final q = _query.trim().toLowerCase();

          final filtered = all.where((m) {
            final matchTitle = q.isEmpty ||
                m.title.toLowerCase().contains(q) ||
                m.author.toLowerCase().contains(q);
            return matchTitle && _matchesGenre(m, activeGenre);
          }).toList();

          final continuing =
              all.where((m) => _progress.containsKey(m.id)).toList();

          final showFeatured =
              all.isNotEmpty && q.isEmpty && activeGenre == null;
          final featured = showFeatured ? all.first : null;

          return CustomScrollView(
            slivers: [
              // Pencarian + Filter Genre
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _search,
                        onChanged: (v) => setState(() => _query = v),
                        decoration: InputDecoration(
                          hintText: 'Cari judul manga atau penulis...',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: _query.isNotEmpty
                              ? IconButton(
                                  tooltip: 'Hapus pencarian',
                                  onPressed: () {
                                    _search.clear();
                                    setState(() => _query = '');
                                  },
                                  icon: const Icon(Icons.close),
                                )
                              : null,
                        ),
                      ),
                      if (genres.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 40,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              _GenreTab(
                                label: 'Semua',
                                selected: activeGenre == null,
                                onTap: () =>
                                    setState(() => _selectedGenre = null),
                              ),
                              ...genres.map(
                                (g) => Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: _GenreTab(
                                    label: g,
                                    selected: activeGenre == g,
                                    onTap: () => setState(() {
                                      _selectedGenre =
                                          activeGenre == g ? null : g;
                                    }),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // Sorotan Utama (Hero Editorial Panel)
              if (featured != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                    child: _FeaturedHeroCard(
                      manga: featured,
                      progress: _progress[featured.id],
                      onOpenDetail: () => _openDetail(featured.id),
                      onQuickRead: featured.chapters.isEmpty
                          ? null
                          : () {
                              final prog = _progress[featured.id];
                              final targetChapter = prog?['chapter'] ??
                                  featured.chapters.first.number;
                              _openReader(featured, targetChapter);
                            },
                    ),
                  ),
                ),

              // Bagian Lanjut Baca
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 26),
                  child: SectionHeading(
                    title: 'LANJUT BACA',
                    subtitle: continuing.isEmpty
                        ? 'Belum ada riwayat baca'
                        : '${continuing.length} judul terakhir dibaca',
                  ),
                ),
              ),
              if (continuing.isEmpty)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
                    child: StateNoticePanel(
                      icon: Icons.auto_stories_outlined,
                      title: 'Rak baca masih kosong',
                      message:
                          'Buka salah satu manga di katalog untuk mulai membaca. '
                          'Halaman terakhirmu akan muncul otomatis di sini.',
                    ),
                  ),
                )
              else
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 224,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                      itemCount: continuing.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 14),
                      itemBuilder: (context, i) {
                        final m = continuing[i];
                        final prog = _progress[m.id]!;
                        final chapNum = prog['chapter'] ?? 1;
                        final pageNum = prog['page'] ?? 1;
                        final totalInChap = m.chapters
                            .where((c) => c.number == chapNum)
                            .firstOrNull
                            ?.images
                            .length;
                        return _ContinueCard(
                          manga: m,
                          chapter: chapNum,
                          page: pageNum,
                          totalPages: totalInChap,
                          onTap: () => _openDetail(m.id),
                        );
                      },
                    ),
                  ),
                ),

              // Bagian Katalog
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 28, bottom: 14),
                  child: SectionHeading(
                    title: 'KATALOG',
                    subtitle: all.isEmpty
                        ? 'Belum ada koleksi'
                        : '${filtered.length} judul ditampilkan',
                    trailing: activeGenre != null || q.isNotEmpty
                        ? TextButton(
                            onPressed: () {
                              _search.clear();
                              setState(() {
                                _query = '';
                                _selectedGenre = null;
                              });
                            },
                            child: const Text('Reset'),
                          )
                        : null,
                  ),
                ),
              ),

              if (all.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                    child: StateNoticePanel(
                      icon: Icons.menu_book_outlined,
                      title: 'Katalog masih kosong',
                      message: admin
                          ? 'Tekan tombol + di kanan atas untuk mencari dan '
                              'menambahkan manga dari AniList.'
                          : 'Belum ada manga yang diterbitkan ke katalog.',
                      actionLabel: admin ? 'Tambah Manga' : null,
                      onAction: admin
                          ? () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const AdminSearchScreen(),
                                ),
                              )
                          : null,
                    ),
                  ),
                )
              else if (filtered.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                    child: StateNoticePanel(
                      icon: Icons.search_off_rounded,
                      title: 'Judul tidak ditemukan',
                      message: q.isNotEmpty
                          ? 'Tidak ada manga yang cocok dengan "$_query".'
                          : 'Tidak ada manga pada genre "$activeGenre".',
                      actionLabel: 'Tampilkan Semua',
                      onAction: () {
                        _search.clear();
                        setState(() {
                          _query = '';
                          _selectedGenre = null;
                        });
                      },
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: _columnsFor(context),
                      mainAxisSpacing: 18,
                      crossAxisSpacing: 14,
                      childAspectRatio: 0.57,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, i) {
                        final m = filtered[i];
                        return _CatalogCard(
                          manga: m,
                          hasProgress: _progress.containsKey(m.id),
                          onTap: () => _openDetail(m.id),
                        );
                      },
                      childCount: filtered.length,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  int _columnsFor(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    if (w >= 1100) return 5;
    if (w >= 800) return 4;
    if (w >= 520) return 3;
    return 2;
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final email = AuthService.currentEmail;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: Text(
          email != null
              ? 'Kamu sedang masuk sebagai $email.'
              : 'Kamu akan keluar dari akun MOCOMANGA.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(88, 42),
            ),
            child: const Text('KELUAR'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await AuthService.signOut();
    }
  }
}

class _GenreTab extends StatelessWidget {
  const _GenreTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    return Material(
      color: selected ? p.ink : p.paperAlt,
      borderRadius: BorderRadius.circular(4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: selected ? p.ink : p.border.withValues(alpha: 0.45),
              width: 1.5,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: selected ? 'RocknRollOne' : null,
              fontSize: 12,
              fontWeight: selected ? FontWeight.w400 : FontWeight.w600,
              color: selected ? p.paper : p.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _FeaturedHeroCard extends StatelessWidget {
  const _FeaturedHeroCard({
    required this.manga,
    required this.progress,
    required this.onOpenDetail,
    required this.onQuickRead,
  });

  final MangaItem manga;
  final Map<String, int>? progress;
  final VoidCallback onOpenDetail;
  final VoidCallback? onQuickRead;

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    final isWide = MediaQuery.sizeOf(context).width >= 680;
    final genreTags = manga.genres
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .take(3)
        .toList();

    final readLabel = progress != null
        ? 'LANJUT BAB ${progress!['chapter']}'
        : (manga.chapters.isNotEmpty
            ? 'BACA BAB ${manga.chapters.first.number}'
            : 'LIHAT DETAIL');

    return InkPanel(
      color: p.paperAlt,
      borderWidth: 2,
      shadowOffset: const Offset(5, 5),
      child: HalftoneBackground(
        gap: 15,
        radius: 2.5,
        fadeRight: true,
        dotColor: p.accent.withValues(alpha: p.isDark ? 0.24 : 0.16),
        child: Padding(
          padding: EdgeInsets.all(isWide ? 20 : 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: onOpenDetail,
                child: Container(
                  width: isWide ? 148 : 106,
                  decoration: BoxDecoration(
                    border: Border.all(color: p.border, width: 2),
                    boxShadow: [
                      BoxShadow(color: p.shadow, offset: const Offset(3, 3)),
                    ],
                  ),
                  child: AspectRatio(
                    aspectRatio: 3 / 4,
                    child: CoverImage(url: manga.coverUrl, title: manga.title),
                  ),
                ),
              ),
              SizedBox(width: isWide ? 20 : 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const StampBadge(label: 'SOROTAN', accent: true),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            manga.chapters.isEmpty
                                ? 'Belum ada bab'
                                : '${manga.chapters.length} bab tersedia',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: p.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    InkWell(
                      onTap: onOpenDetail,
                      child: Text(
                        manga.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'RocknRollOne',
                          fontSize: isWide ? 24 : 18,
                          height: 1.15,
                          color: p.ink,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      manga.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: p.muted),
                    ),
                    if (genreTags.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: genreTags
                            .map((g) => StampBadge(label: g))
                            .toList(),
                      ),
                    ],
                    if (manga.synopsis.isNotEmpty && isWide) ...[
                      const SizedBox(height: 10),
                      Text(
                        manga.synopsis,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: p.ink.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        ElevatedButton(
                          onPressed: onQuickRead ?? onOpenDetail,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: p.accent,
                            foregroundColor: p.onAccent,
                            minimumSize: const Size(120, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            side: BorderSide(color: p.border, width: 1.5),
                          ),
                          child: Text(readLabel),
                        ),
                        if (onQuickRead != null)
                          OutlinedButton(
                            onPressed: onOpenDetail,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(96, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              backgroundColor: p.paper,
                            ),
                            child: const Text('Detail'),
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

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({
    required this.manga,
    required this.chapter,
    required this.page,
    required this.totalPages,
    required this.onTap,
  });

  final MangaItem manga;
  final int chapter;
  final int page;
  final int? totalPages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    final ratio = (totalPages != null && totalPages! > 0)
        ? (page / totalPages!).clamp(0.05, 1.0)
        : null;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        width: 132,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: p.border, width: 1.5),
                  boxShadow: [
                    BoxShadow(color: p.shadow, offset: const Offset(3, 3)),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CoverImage(url: manga.coverUrl, title: manga.title),
                    Positioned(
                      left: 6,
                      bottom: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        color: p.ink,
                        child: Text(
                          'BAB $chapter',
                          style: TextStyle(
                            fontFamily: 'RocknRollOne',
                            fontSize: 10,
                            color: p.paper,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              manga.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'RocknRollOne',
                fontSize: 13,
                color: p.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              totalPages != null
                  ? 'Hal $page / $totalPages'
                  : 'Halaman $page',
              style: TextStyle(fontSize: 11, color: p.muted),
            ),
            if (ratio != null) ...[
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 4,
                  backgroundColor: p.screen,
                  color: p.accent,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CatalogCard extends StatefulWidget {
  const _CatalogCard({
    required this.manga,
    required this.hasProgress,
    required this.onTap,
  });

  final MangaItem manga;
  final bool hasProgress;
  final VoidCallback onTap;

  @override
  State<_CatalogCard> createState() => _CatalogCardState();
}

class _CatalogCardState extends State<_CatalogCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final firstGenre = widget.manga.genres
        .split(',')
        .map((e) => e.trim())
        .firstWhere((e) => e.isNotEmpty, orElse: () => '');

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AnimatedContainer(
                duration: disableAnim
                    ? Duration.zero
                    : const Duration(milliseconds: 140),
                transform: _hovered && !disableAnim
                    ? Matrix4.translationValues(-2, -2, 0)
                    : Matrix4.identity(),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: p.border, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: p.shadow,
                      offset: _hovered
                          ? const Offset(5, 5)
                          : const Offset(3, 3),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CoverImage(
                      url: widget.manga.coverUrl,
                      title: widget.manga.title,
                    ),
                    Positioned(
                      right: 6,
                      bottom: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        color: widget.hasProgress ? p.accent : p.ink,
                        child: Text(
                          widget.manga.chapters.isEmpty
                              ? 'BARU'
                              : '${widget.manga.chapters.length} BAB',
                          style: TextStyle(
                            fontFamily: 'RocknRollOne',
                            fontSize: 10,
                            color: widget.hasProgress ? p.onAccent : p.paper,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.manga.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'RocknRollOne',
                fontSize: 13,
                height: 1.25,
                color: p.ink,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              firstGenre.isNotEmpty ? firstGenre : widget.manga.author,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: p.muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// Loading placeholder rapi sebelum data Firestore tiba.
class _CatalogLoadingSkeleton extends StatelessWidget {
  const _CatalogLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          height: 50,
          decoration: BoxDecoration(
            color: p.paperAlt,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: p.border.withValues(alpha: 0.3)),
          ),
        ),
        const SizedBox(height: 20),
        InkPanel(
          color: p.paperAlt,
          hasShadow: false,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 106,
                height: 142,
                color: p.screen,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(width: 90, height: 18, color: p.screen),
                    const SizedBox(height: 10),
                    Container(width: double.infinity, height: 22, color: p.screen),
                    const SizedBox(height: 8),
                    Container(width: 140, height: 14, color: p.screen),
                    const SizedBox(height: 18),
                    Container(width: 130, height: 40, color: p.screen),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: p.ink),
              ),
              const SizedBox(width: 10),
              Text(
                'Memuat katalog manga...',
                style: TextStyle(fontSize: 13, color: p.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Tampil kalau Firestore gagal dibaca (misal database belum dibuat).
class _CatalogError extends StatelessWidget {
  const _CatalogError({required this.error});

  final String error;

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: InkPanel(
            color: p.paperAlt,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const StampBadge(label: 'GANGGUAN', accent: true),
                const SizedBox(height: 12),
                Text(
                  'KATALOG TIDAK BISA DIMUAT',
                  style: TextStyle(
                    fontFamily: 'RocknRollOne',
                    fontSize: 20,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Pastikan Firestore sudah dibuat di Firebase Console '
                  '(Build -> Firestore Database) dan rules mengizinkan '
                  'pengguna login untuk membaca.',
                  style: TextStyle(fontSize: 14, height: 1.5, color: p.ink),
                ),
                const SizedBox(height: 12),
                SelectableText(
                  error,
                  style: TextStyle(fontSize: 12, color: p.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
