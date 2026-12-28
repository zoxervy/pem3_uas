import '../models/pesanan.dart';
import '../services/cetak_struk.dart';
import '../ui.dart';
import 'dialogs.dart';

class TombolCetakStruk extends StatefulWidget {
  const TombolCetakStruk({super.key, required this.pesanan});

  final Pesanan pesanan;

  @override
  State<TombolCetakStruk> createState() => _TombolCetakStrukState();
}

class _TombolCetakStrukState extends State<TombolCetakStruk> {
  bool _membuka = false;

  Future<void> _cetak() async {
    setState(() => _membuka = true);
    final terbuka = await cetakStruk(widget.pesanan);
    if (!mounted) return;
    setState(() => _membuka = false);
    if (!terbuka) {
      snack(
        context,
        'Dialog cetak tidak bisa dibuka. Coba lagi di browser yang terhubung ke printer.',
        error: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: _membuka || !widget.pesanan.sudahDibayar ? null : _cetak,
      icon: const Icon(Icons.print_outlined),
      label: Text(
        _membuka ? 'Membuka dialog cetak…' : 'Verifikasi & cetak struk',
      ),
    );
  }
}
