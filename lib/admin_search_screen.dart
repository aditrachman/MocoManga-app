import 'package:flutter/material.dart';

import 'add_manga_screen.dart';
import 'services/anilist.dart';
import 'services/auth_service.dart';
import 'services/catalog.dart';
import 'theme.dart';
import 'widgets/cover_image.dart';
import 'widgets/manga_ui.dart';

/// Admin: cari judul di AniList, pilih, lalu lengkapi form.
class AdminSearchScreen extends StatefulWidget {
  const AdminSearchScreen({super.key});

  @override
  State<AdminSearchScreen> createState() => _AdminSearchScreenState();
}

class _AdminSearchScreenState extends State<AdminSearchScreen> {
  final _query = TextEditingController();
  bool _busy = false;
  String? _error;
  List<SearchManga> _results = const [];
  bool _searched = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _query.text.trim();
    if (q.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final results = await searchMangaAniList(q);
      if (!mounted) return;
      setState(() {
        _results = results;
        _searched = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    final admin = isAdmin(AuthService.currentEmail);

    if (!admin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Tambah Manga')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: const StateNoticePanel(
                icon: Icons.lock_outline,
                title: 'Akses terbatas',
                message: 'Halaman ini hanya tersedia untuk akun admin.',
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cari di AniList'),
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
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          InkPanel(
            color: p.paperAlt,
            shadowOffset: const Offset(3, 3),
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const StampBadge(label: 'ADMIN · ANILIST', inverted: true),
                const SizedBox(height: 10),
                Text(
                  'Cari metadata manga resmi dari AniList sebelum menambah bab.',
                  style: TextStyle(fontSize: 13, color: p.muted),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _query,
                        onSubmitted: (_) => _search(),
                        textInputAction: TextInputAction.search,
                        decoration: const InputDecoration(
                          hintText: 'Contoh: One Piece, Dandadan...',
                          prefixIcon: Icon(Icons.search),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: _busy ? null : _search,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: p.accent,
                        foregroundColor: p.onAccent,
                        side: BorderSide(color: p.border, width: 1.5),
                        minimumSize: const Size(92, 52),
                      ),
                      child: _busy
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: p.onAccent,
                              ),
                            )
                          : const Text('CARI'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (_error != null)
            StateNoticePanel(
              icon: Icons.wifi_off_rounded,
              title: 'Pencarian AniList gagal',
              message: '$_error\nPeriksa koneksi lalu coba cari ulang.',
              actionLabel: 'Coba Lagi',
              onAction: _search,
              isError: true,
            )
          else if (!_searched)
            const StateNoticePanel(
              icon: Icons.travel_explore_rounded,
              title: 'Siap mencari judul',
              message:
                  'Ketik judul manga pada kolom di atas untuk menarik sampul, penulis, genre, dan sinopsis.',
            )
          else if (_results.isEmpty)
            const StateNoticePanel(
              icon: Icons.search_off_rounded,
              title: 'Tidak ada hasil',
              message: 'Coba gunakan judul bahasa Inggris atau Romaji.',
            )
          else ...[
            Text(
              '${_results.length} hasil ditemukan',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: p.muted,
              ),
            ),
            const SizedBox(height: 10),
            ..._results.map(
              (r) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ResultTile(
                  result: r,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => AddMangaScreen(result: r),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({required this.result, required this.onTap});

  final SearchManga result;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    return InkPanel(
      color: p.paper,
      shadowOffset: const Offset(3, 3),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(5),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 64,
                height: 86,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(color: p.border, width: 1.5),
                ),
                clipBehavior: Clip.antiAlias,
                child: CoverImage(url: result.coverUrl, title: result.title),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      result.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'RocknRollOne',
                        fontSize: 15,
                        height: 1.2,
                        color: p.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      result.author.isNotEmpty
                          ? result.author
                          : 'Penulis tidak tercatat',
                      style: TextStyle(fontSize: 12, color: p.muted),
                    ),
                    if (result.genres.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        result.genres,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: p.isDark ? p.accent : p.accentDark,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: p.paperAlt,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: p.border, width: 1.2),
                ),
                child: Icon(Icons.add_rounded, color: p.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
