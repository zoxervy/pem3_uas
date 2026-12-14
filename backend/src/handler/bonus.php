<?php

declare(strict_types=1);

// F-18: bonus waitress (estimasi, tidak mengubah tagihan dan tidak membayar apa pun).
// Dasar: pesanan lunas yang sudah disajikan, dihitung per waitress per hari (tanggal waktu_antar,
// zona waktu aplikasi), diurutkan waktu_antar lalu id. Pesanan ke-1..5 = 1%, ke-6..10 = 2%,
// ke-11 dst = 3% dari total pesanan itu; dibulatkan ke rupiah terdekat per pesanan.
// Tidak retroaktif: naik tier hanya berlaku untuk pesanan berikutnya. Tier kembali ke awal tiap hari.

const BONUS_TIER = [
    ['dari' => 1, 'sampai' => 5, 'persen' => 1],
    ['dari' => 6, 'sampai' => 10, 'persen' => 2],
    ['dari' => 11, 'sampai' => null, 'persen' => 3],
];
const BONUS_KETERANGAN = 'Bonus dihitung per hari dari pesanan lunas yang sudah diantar (disajikan) oleh waitress tersebut, urut waktu antar. '
    . 'Pesanan ke-1 s.d. 5: 1%, ke-6 s.d. 10: 2%, ke-11 dst: 3% dari nilai pesanan, dibulatkan per pesanan. '
    . 'Tier tidak berlaku mundur dan mulai lagi dari awal setiap hari. Pesanan batal atau belum diantar tidak dihitung. '
    . 'Angka ini estimasi, tidak mengubah tagihan pelanggan dan tidak dibayarkan otomatis.';

/** Persen bonus untuk pesanan ke-[$urutan] pada hari itu. */
function persenBonus(int $urutan): int
{
    foreach (BONUS_TIER as $t) {
        if ($t['sampai'] === null || $urutan <= $t['sampai']) {
            return $t['persen'];
        }
    }

    return 0;
}

/** Bonus satu pesanan, dibulatkan ke rupiah terdekat (setengah ke atas). */
function nilaiBonus(int $total, int $urutan): int
{
    return intdiv($total * persenBonus($urutan) + 50, 100);
}

/**
 * Rekap bonus per waitress untuk tanggal [$dari]..[$sampai] (YYYY-MM-DD).
 * Kalau [$waiterId] diisi, hanya waitress itu. Hasil: [waiter_id => rekap].
 */
function rekapBonus(string $dari, string $sampai, ?int $waiterId = null): array
{
    $sql = "SELECT p.id, p.waiter_id, p.total, DATE(p.waktu_antar) hari, u.nama FROM pesanan p
        JOIN users u ON u.id = p.waiter_id
        WHERE p.status = 'disajikan' AND p.waktu_bayar IS NOT NULL AND p.waktu_antar IS NOT NULL
        AND DATE(p.waktu_antar) BETWEEN ? AND ?";
    $param = [$dari, $sampai];
    if ($waiterId !== null) {
        $sql .= ' AND p.waiter_id = ?';
        $param[] = $waiterId;
    }
    $hasil = [];
    $urutan = [];
    foreach (Db::semua("$sql ORDER BY p.waiter_id, hari, p.waktu_antar, p.id", $param) as $p) {
        $w = (int) $p['waiter_id'];
        $ke = $urutan[$w][$p['hari']] = ($urutan[$w][$p['hari']] ?? 0) + 1;
        $hasil[$w] ??= ['waiter_id' => $w, 'nama' => $p['nama'], 'pesanan_disajikan' => 0, 'nilai_pesanan' => 0, 'bonus' => 0];
        $hasil[$w]['pesanan_disajikan']++;
        $hasil[$w]['nilai_pesanan'] += (int) $p['total'];
        $hasil[$w]['bonus'] += nilaiBonus((int) $p['total'], $ke);
    }

    return $hasil;
}

/** Bonus hari ini milik satu waitress, plus posisi tier untuk pesanan berikutnya. */
function bonusHariIni(int $waiterId): array
{
    $r = rekapBonus(hariIni(), hariIni(), $waiterId)[$waiterId] ?? ['pesanan_disajikan' => 0, 'nilai_pesanan' => 0, 'bonus' => 0];
    $berikut = $r['pesanan_disajikan'] + 1;
    $naik = null;
    foreach (BONUS_TIER as $t) {
        if ($t['dari'] > $berikut) {
            $naik = ['mulai_pesanan_ke' => $t['dari'], 'persen' => $t['persen']];
            break;
        }
    }

    return [
        'tanggal' => hariIni(),
        'pesanan_disajikan' => $r['pesanan_disajikan'],
        'nilai_pesanan' => $r['nilai_pesanan'],
        'bonus' => $r['bonus'],
        'pesanan_berikutnya_ke' => $berikut,
        'persen_berikutnya' => persenBonus($berikut),
        'tier_berikutnya' => $naik,
        'aturan' => BONUS_TIER,
        'keterangan' => BONUS_KETERANGAN,
    ];
}
