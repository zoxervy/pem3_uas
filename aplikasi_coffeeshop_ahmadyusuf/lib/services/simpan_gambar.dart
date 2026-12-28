import 'dart:typed_data';

import 'simpan_gambar_stub.dart' if (dart.library.js_interop) 'simpan_gambar_web.dart' as platform;

enum StatusSimpanGambar { berhasil, tidakDidukung, gagal }

/// Hasil penyimpanan gambar struk beserta pesan yang bisa langsung ditampilkan ke pengguna.
class HasilSimpanGambar {
  const HasilSimpanGambar._(this.status, this.pesan);

  const HasilSimpanGambar.berhasil([String pesan = 'Struk berhasil disimpan sebagai gambar PNG.'])
      : this._(StatusSimpanGambar.berhasil, pesan);

  const HasilSimpanGambar.tidakDidukung([
    String pesan = 'Simpan struk sebagai gambar hanya didukung di browser web. Gunakan tangkapan layar perangkat.',
  ]) : this._(StatusSimpanGambar.tidakDidukung, pesan);

  const HasilSimpanGambar.gagal([
    String pesan = 'Gagal menyimpan gambar struk. Coba lagi atau gunakan tangkapan layar.',
  ]) : this._(StatusSimpanGambar.gagal, pesan);

  final StatusSimpanGambar status;
  final String pesan;

  bool get berhasil => status == StatusSimpanGambar.berhasil;
}

typedef PenyimpanGambar = Future<HasilSimpanGambar> Function(Uint8List bytes, String namaFile);

/// Membuat nama file PNG yang aman dari kode pesanan, mis. `struk-ORD-20261124-001.png`.
String namaFileStruk(String kodePesanan) {
  final bersih = kodePesanan
      .trim()
      .replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '-')
      .replaceAll(RegExp(r'-+'), '-')
      .replaceAll(RegExp(r'^-|-$'), '');
  return 'struk-${bersih.isEmpty ? 'pesanan' : bersih}.png';
}

/// Menyimpan bytes PNG ke perangkat (unduh file di Flutter Web).
Future<HasilSimpanGambar> simpanGambarPng(Uint8List bytes, String namaFile) async {
  if (bytes.isEmpty) {
    return const HasilSimpanGambar.gagal('Gambar struk kosong. Coba simpan ulang.');
  }
  return platform.simpanGambarPngPlatform(bytes, namaFile);
}
