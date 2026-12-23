/// Ambil URL gambar dari teks tempelan, urutan baris dipertahankan.
/// Baris kosong dan teks yang bukan URL diabaikan.
List<String> parseBulkImageUrls(String text) => text
    .split(RegExp(r'[\r\n]+'))
    .map((line) => line.trim())
    .where((line) => line.startsWith('http://') || line.startsWith('https://'))
    .toList();
