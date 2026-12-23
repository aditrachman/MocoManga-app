import 'package:flutter/material.dart';

import 'detail_screen.dart';
import 'services/anilist.dart';
import 'services/catalog.dart';
import 'theme.dart';
import 'widgets/cover_image.dart';
import 'widgets/manga_ui.dart';

/// Admin: lengkapi data dari AniList, simpan ke Firestore,
/// lalu langsung masuk ke detail untuk menambah bab.
class AddMangaScreen extends StatefulWidget {
  const AddMangaScreen({super.key, required this.result});

  final SearchManga result;

  @override
  State<AddMangaScreen> createState() => _AddMangaScreenState();
}

class _AddMangaScreenState extends State<AddMangaScreen> {
  late final _title = TextEditingController(text: widget.result.title);
  late final _author = TextEditingController(text: widget.result.author);
  late final _genres = TextEditingController(text: widget.result.genres);
  late final _synopsis = TextEditingController(text: widget.result.synopsis);
  late final _cover = TextEditingController(text: widget.result.coverUrl);
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_title, _author, _genres, _synopsis, _cover]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Judul wajib diisi.')),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final id = await CatalogService.addManga(
        title: _title.text.trim(),
        author: _author.text.trim(),
        genres: _genres.text.trim(),
        synopsis: _synopsis.text.trim(),
        coverUrl: _cover.text.trim(),
        sourceId: widget.result.sourceId,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => DetailScreen(mangaId: id)),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = MangaPalette.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lengkapi Data Seri'),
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
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 78,
                  height: 104,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(color: p.border, width: 1.5),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: CoverImage(
                    url: _cover.text.trim(),
                    title: _title.text.trim(),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const StampBadge(label: 'DATA ANILIST', inverted: true),
                      const SizedBox(height: 8),
                      Text(
                        'Pratinjau sampul & metadata',
                        style: TextStyle(
                          fontFamily: 'RocknRollOne',
                          fontSize: 15,
                          color: p.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Periksa atau ubah isian di bawah sebelum menyimpan ke katalog Firestore.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.45,
                          color: p.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _title,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Judul'),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _author,
            decoration: const InputDecoration(labelText: 'Penulis'),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _genres,
            decoration: const InputDecoration(labelText: 'Genre'),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _synopsis,
            maxLines: 5,
            decoration: const InputDecoration(labelText: 'Sinopsis'),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _cover,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'URL sampul',
              hintText: 'https://...',
            ),
          ),
          const SizedBox(height: 22),
          ElevatedButton.icon(
            onPressed: _busy ? null : _save,
            style: ElevatedButton.styleFrom(
              backgroundColor: p.accent,
              foregroundColor: p.onAccent,
              side: BorderSide(color: p.border, width: 1.5),
            ),
            icon: _busy
                ? const SizedBox.shrink()
                : const Icon(Icons.save_outlined),
            label: _busy
                ? SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: p.onAccent,
                    ),
                  )
                : const Text('SIMPAN & TAMBAH BAB'),
          ),
        ],
      ),
    );
  }
}
