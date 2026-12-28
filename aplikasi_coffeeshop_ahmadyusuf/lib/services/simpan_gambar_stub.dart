import 'dart:typed_data';

import 'simpan_gambar.dart';

Future<HasilSimpanGambar> simpanGambarPngPlatform(Uint8List bytes, String namaFile) async {
  return const HasilSimpanGambar.tidakDidukung();
}
