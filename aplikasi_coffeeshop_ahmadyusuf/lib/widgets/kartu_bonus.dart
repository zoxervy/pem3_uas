import '../models/json_util.dart';
import '../ui.dart';
import 'format.dart';

/// F-18: aturan bonus dari server -> "ke-1-5: 1% · ke-6-10: 2% · ke-11 dst: 3%".
String teksAturanBonus(List? aturan) => (aturan ?? []).map((t) {
      final m = t as Map;
      final sampai = m['sampai'] == null ? ' dst' : '-${toInt(m['sampai'])}';
      return 'ke-${toInt(m['dari'])}$sampai: ${toInt(m['persen'])}%';
    }).join(' · ');

/// Kartu bonus hari ini milik waitress yang login (angka dihitung server).
class KartuBonus extends StatelessWidget {
  const KartuBonus(this.bonus, {super.key});

  final Map<String, dynamic> bonus;

  @override
  Widget build(BuildContext context) {
    final naik = bonus['tier_berikutnya'] as Map?;
    final kecil = TextStyle(fontSize: 12, color: Theme.of(context).hintColor);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.workspace_premium_outlined, color: Color(0xFF2E7D32)),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Estimasi bonus: ${rupiah(toInt(bonus['bonus']))}',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
          ]),
          const SizedBox(height: 4),
          Text('${toInt(bonus['pesanan_disajikan'])} pesanan diantar, nilai ${rupiah(toInt(bonus['nilai_pesanan']))}'),
          Text(
            'Pesanan berikutnya (ke-${toInt(bonus['pesanan_berikutnya_ke'])}): ${toInt(bonus['persen_berikutnya'])}%'
            '${naik == null ? '' : ' · mulai ke-${toInt(naik['mulai_pesanan_ke'])}: ${toInt(naik['persen'])}%'}',
          ),
          const Divider(height: 20),
          Text('Aturan per hari: ${teksAturanBonus(bonus['aturan'] as List?)}', style: kecil),
          const SizedBox(height: 4),
          Text(toStr(bonus['keterangan']), style: kecil),
        ]),
      ),
    );
  }
}
