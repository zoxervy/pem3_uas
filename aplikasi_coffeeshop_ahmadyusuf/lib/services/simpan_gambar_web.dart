import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'simpan_gambar.dart';

/// Mengunduh PNG lewat Blob + anchor download (kompatibel dengan dart2js dan --wasm).
Future<HasilSimpanGambar> simpanGambarPngPlatform(Uint8List bytes, String namaFile) async {
  try {
    final body = web.document.body;
    if (body == null) {
      return const HasilSimpanGambar.gagal(
        'Halaman browser belum siap untuk mengunduh struk. Coba lagi.',
      );
    }

    final blob = web.Blob(
      <web.BlobPart>[bytes.toJS].toJS,
      web.BlobPropertyBag(type: 'image/png'),
    );
    final url = web.URL.createObjectURL(blob);
    final anchor = web.HTMLAnchorElement()
      ..href = url
      ..download = namaFile
      ..rel = 'noopener'
      ..style.display = 'none';

    body.append(anchor);
    try {
      anchor.click();
    } finally {
      anchor.remove();
      // Tunda revoke agar Safari/Firefox sempat membaca blob sebelum URL dilepas.
      Timer(const Duration(seconds: 5), () {
        try {
          web.URL.revokeObjectURL(url);
        } catch (_) {}
      });
    }

    return HasilSimpanGambar.berhasil('Struk disimpan sebagai $namaFile.');
  } catch (_) {
    return const HasilSimpanGambar.gagal(
      'Browser gagal mengunduh gambar struk. Coba lagi atau gunakan tangkapan layar.',
    );
  }
}
