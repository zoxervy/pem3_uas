<?php

declare(strict_types=1);

// Test API:  php tests/uji_api.php
// Semua data uji dibuat di dalam satu transaksi lalu di-ROLLBACK, jadi database tidak berubah.

putenv('RATE_LIMIT=0');
require __DIR__ . '/../src/bootstrap.php';

$app = buatApp();
Db::pdo()->beginTransaction();
$lulus = 0;
$gagal = [];

function uji(string $nama, callable $f): void
{
    global $lulus, $gagal;
    try {
        Db::transaksi($f);
        $lulus++;
        echo "  ✓ $nama\n";
    } catch (Throwable $e) {
        $gagal[] = $nama;
        echo "  ✗ $nama\n      " . $e->getMessage() . "\n";
    }
}

/** Panggil API seperti dari aplikasi; hasil [status, data JSON]. */
function api(string $method, string $url, array $body = [], ?string $token = null): array
{
    global $app;
    [$path, $qs] = array_pad(explode('?', $url, 2), 2, '');
    parse_str($qs, $query);
    [$status, $data] = $app->tangani(new Req($method, $path, $query, $body, $token, '127.0.0.1'));

    return [$status, json_decode((string) json_encode($data), true)];
}

function harus(bool $kondisi, string $pesan): void
{
    if (!$kondisi) {
        throw new RuntimeException($pesan);
    }
}

function status(array $res, int $harus, string $ket): array
{
    harus($res[0] === $harus, "$ket: status {$res[0]}, seharusnya $harus. " . json_encode($res[1], JSON_UNESCAPED_UNICODE));

    return $res[1];
}

function userBaru(string $role, string $nama = 'Uji', array $lain = []): array
{
    $username = 'uji_' . acak(8);
    $id = Db::sisip('users', [
        'nama' => $nama, 'username' => $username, 'password' => password_hash('rahasia1', PASSWORD_BCRYPT, ['cost' => 4]),
        'role' => $role, 'aktif' => $lain['aktif'] ?? 1, 'created_at' => sekarang(), 'updated_at' => sekarang(),
    ]);

    return ['id' => $id, 'username' => $username, 'nama' => $nama, 'token' => Auth::buatToken($id)];
}

/** Kategori, 2 menu (kopi 25.000, teh 5.000), dan 1 meja baru. */
function siapkan(): array
{
    $k = Db::sisip('kategori', ['nama_kategori' => 'Uji ' . acak(4)]);
    $kopi = Db::sisip('menu', ['kategori_id' => $k, 'nama_menu' => 'Kopi Uji', 'harga' => 25000]);
    $teh = Db::sisip('menu', ['kategori_id' => $k, 'nama_menu' => 'Teh Uji', 'harga' => 5000]);
    $kode = acak(32);
    $meja = Db::sisip('meja', ['nomor_meja' => 'U' . acak(5), 'kapasitas' => 4, 'kode_qr' => $kode]);

    return [$kopi, $teh, $meja, $kode];
}

function pelangganPesan(string $kode, array $items): array
{
    $p = status(api('POST', "/publik/meja/$kode/pesanan", ['nama_pelanggan' => 'Andi', 'items' => $items]), 201, 'pesan');
    harus($p['status'] === 'menunggu_konfirmasi' && strlen($p['token']) === 40, 'pesanan baru harus menunggu_konfirmasi + token');

    return $p;
}

echo "API coffee shop (PHP native)\n";

uji('login benar, salah, nonaktif, input kosong', function () {
    $u = userBaru('kasir');
    $off = userBaru('kasir', 'Off', ['aktif' => 0]);
    status(api('POST', '/login', ['username' => $u['username'], 'password' => 'salah']), 401, 'password salah');
    status(api('POST', '/login', ['username' => $off['username'], 'password' => 'rahasia1']), 403, 'akun nonaktif');
    status(api('POST', '/login', []), 422, 'input kosong');
    $d = status(api('POST', '/login', ['username' => $u['username'], 'password' => 'rahasia1']), 200, 'login benar');
    harus($d['user']['role'] === 'kasir' && $d['user']['aktif'] === true && !isset($d['user']['password']), 'data user benar, tanpa password');
    $me = status(api('GET', '/me', [], $d['token']), 200, 'token baru bisa dipakai');
    harus($me['id'] === $u['id'], '/me mengembalikan user yang login');
    status(api('POST', '/logout', [], $d['token']), 200, 'logout');
    status(api('GET', '/me', [], $d['token']), 401, 'token setelah logout ditolak');
});

uji('akses dibatasi per role', function () {
    status(api('GET', '/menu'), 401, 'tanpa token');
    status(api('GET', '/menu', [], '999|palsu'), 401, 'token palsu');
    $w = userBaru('waitress');
    foreach (['/users', '/waitress', '/laporan/penjualan', '/log-aktivitas', '/riwayat'] as $url) {
        status(api('GET', $url, [], $w['token']), 403, "waitress ke $url");
    }
    status(api('POST', '/menu', [], $w['token']), 403, 'waitress tambah menu');
    status(api('GET', '/tidak-ada', [], $w['token']), 404, 'endpoint tidak ada');
});

uji('QR meja tidak dikenal; kode QR hanya untuk admin', function () {
    [, , , $kode] = siapkan();
    status(api('GET', '/publik/meja/ngawur'), 404, 'QR salah');
    $d = status(api('GET', "/publik/meja/$kode"), 200, 'menu publik');
    harus(!isset($d['meja']['kode_qr']) && count($d['menu']) >= 2, 'menu tampil, kode QR tidak bocor');
    harus(is_bool($d['menu'][0]['tersedia']) && isset($d['menu'][0]['kategori']['nama_kategori']), 'format menu sama seperti sebelumnya');
    $w = userBaru('waitress');
    $meja = status(api('GET', '/meja', [], $w['token']), 200, 'meja waitress');
    harus(!isset($meja[0]['kode_qr']), 'waitress tidak melihat kode QR');
    $a = userBaru('admin');
    $meja = status(api('GET', '/meja', [], $a['token']), 200, 'meja admin');
    harus(isset($meja[0]['kode_qr']), 'admin melihat kode QR');
});

uji('alur lengkap: QR -> tugaskan -> validasi -> bayar -> antar', function () {
    [$kopi, $teh, $mejaId, $kode] = siapkan();
    $rina = userBaru('waitress', 'Rina Uji');
    $budi = userBaru('waitress', 'Budi Uji');
    $kasir = userBaru('kasir', 'Kasir Uji');
    $admin = userBaru('admin');
    $sebelum = status(api('GET', '/laporan/penjualan', [], $admin['token']), 200, 'laporan awal');

    $p = pelangganPesan($kode, [['menu_id' => $kopi, 'jumlah' => 2], ['menu_id' => $teh, 'jumlah' => 1, 'catatan' => 'tanpa es']]);
    $id = $p['id'];
    harus($p['total'] === 55000 && $p['detail'][1]['catatan'] === 'tanpa es', 'total dihitung server: 55.000');
    harus(Db::nilai('SELECT status FROM meja WHERE id = ?', [$mejaId]) === 'terisi', 'meja jadi terisi');
    $s = status(api('GET', "/publik/pesanan/{$p['token']}"), 200, 'status pelanggan');
    harus(!isset($s['kode_bayar']) && !isset($s['token']), 'status pelanggan tidak membocorkan kode bayar');

    status(api('POST', "/pesanan/$id/tugaskan", ['waiter_id' => $kasir['id']], $kasir['token']), 422, 'tugaskan ke bukan waitress');
    $t = status(api('POST', "/pesanan/$id/tugaskan", ['waiter_id' => $rina['id']], $kasir['token']), 200, 'tugaskan ke Rina');
    harus($t['waiter']['nama'] === 'Rina Uji', 'waiter tercatat');

    $daftarBudi = status(api('GET', '/pesanan', [], $budi['token']), 200, 'daftar Budi');
    harus(!in_array($id, array_column($daftarBudi, 'id'), true), 'pesanan Rina tidak muncul di daftar Budi');
    status(api('POST', "/pesanan/$id/konfirmasi", [], $budi['token']), 403, 'Budi validasi tugas Rina');
    status(api('POST', "/pesanan/$id/ambil", [], $budi['token']), 422, 'Budi ambil tugas Rina');

    $u = status(api('PUT', "/pesanan/$id/items", ['items' => [['menu_id' => $kopi, 'jumlah' => 3]]], $rina['token']), 200, 'Rina ubah item');
    harus($u['total'] === 75000, 'total dihitung ulang: 75.000');
    status(api('POST', '/publik/bayar/apasaja'), 404, 'kode bayar ngawur');
    $k = status(api('POST', "/pesanan/$id/konfirmasi", [], $rina['token']), 200, 'Rina validasi');
    harus($k['status'] === 'menunggu_pembayaran' && strlen($k['kode_bayar']) === 40, 'QR bayar dibuat');
    status(api('PUT', "/pesanan/$id/items", ['items' => [['menu_id' => $teh, 'jumlah' => 1]]], $rina['token']), 422, 'ubah item setelah validasi (NF-02)');
    status(api('POST', "/pesanan/$id/antar", [], $rina['token']), 422, 'antar sebelum bayar');

    $info = status(api('GET', "/publik/bayar/{$k['kode_bayar']}"), 200, 'info tagihan');
    harus($info['total'] === 75000, 'tagihan 75.000');
    $b = status(api('POST', "/publik/bayar/{$k['kode_bayar']}"), 200, 'bayar QR');
    harus($b['status'] === 'lunas' && $b['metode_bayar'] === 'qris' && $b['waktu_bayar'] !== null, 'lunas lewat QRIS');
    status(api('POST', "/publik/bayar/{$k['kode_bayar']}"), 422, 'bayar dua kali');
    status(api('POST', "/pesanan/$id/batal", [], $kasir['token']), 422, 'batal setelah dibayar');

    $a = status(api('POST', "/pesanan/$id/antar", [], $rina['token']), 200, 'antar');
    harus($a['status'] === 'disajikan' && $a['waktu_antar'] !== null, 'disajikan');
    harus(Db::nilai('SELECT status FROM meja WHERE id = ?', [$mejaId]) === 'kosong', 'meja kosong lagi');

    $log = array_column(Db::semua('SELECT aksi, user_id FROM log_aktivitas WHERE pesanan_id = ?', [$id]), 'user_id', 'aksi');
    foreach (['pesan_qr', 'tugaskan', 'ubah_pesanan', 'konfirmasi_pesanan', 'bayar_online', 'antar_pesanan'] as $aksi) {
        harus(array_key_exists($aksi, $log), "log $aksi tercatat");
    }
    harus($log['pesan_qr'] === null, 'aksi pelanggan tercatat tanpa user');

    $sesudah = status(api('GET', '/laporan/penjualan', [], $admin['token']), 200, 'laporan akhir');
    harus($sesudah['total_pendapatan'] - $sebelum['total_pendapatan'] === 75000, 'laporan bertambah 75.000');
    harus(is_int($sesudah['per_waitress'][0]['total']), 'angka laporan berupa angka, bukan teks');
    $dash = status(api('GET', '/dashboard', [], $admin['token']), 200, 'dashboard admin');
    harus(is_int($dash['performa_waitress'][0]['total']), 'angka dashboard berupa angka (penyebab layar abu-abu dulu)');
    $riwayat = status(api('GET', '/riwayat', [], $kasir['token']), 200, 'riwayat kasir');
    harus(in_array($id, array_column($riwayat, 'id'), true), 'masuk riwayat');
});

uji('waitress ambil sendiri, kasir terima tunai', function () {
    [$kopi, , , $kode] = siapkan();
    $rina = userBaru('waitress', 'Rina KasirTest');
    $kasir = userBaru('kasir', 'Sari KasirTest');
    $dashAwal = status(api('GET', '/dashboard', [], $kasir['token']), 200, 'dashboard kasir awal');
    $id = pelangganPesan($kode, [['menu_id' => $kopi, 'jumlah' => 2]])['id'];
    harus(in_array($id, array_column(status(api('GET', '/pesanan', [], $rina['token']), 200, 'daftar'), 'id'), true), 'pesanan baru terlihat');
    status(api('POST', "/pesanan/$id/ambil", [], $rina['token']), 200, 'ambil');
    status(api('POST', "/pesanan/$id/konfirmasi", [], $rina['token']), 200, 'validasi');
    status(api('POST', "/pesanan/$id/bayar", ['bayar' => 40000], $kasir['token']), 422, 'uang kurang');
    $b = status(api('POST', "/pesanan/$id/bayar", ['bayar' => 60000], $kasir['token']), 200, 'bayar tunai');
    harus($b['kembalian'] === 10000 && $b['metode_bayar'] === 'tunai' && $b['kasir_id'] === $kasir['id'], 'kembalian & kasir tercatat');
    $dashAkhir = status(api('GET', '/dashboard', [], $kasir['token']), 200, 'dashboard kasir akhir');
    harus($dashAkhir['tunai_shift'] - $dashAwal['tunai_shift'] === 50000, 'tunai_shift kasir bertambah 50.000');
    $log = Db::satu("SELECT user_id, keterangan FROM log_aktivitas WHERE pesanan_id = ? AND aksi = 'konfirmasi_bayar'", [$id]);
    harus($log !== null && (int) $log['user_id'] === $kasir['id'] && str_starts_with($log['keterangan'], 'Kasir Sari KasirTest '), 'log konfirmasi bayar kasir akurat');
});

uji('waitress terima tunai: otorisasi, status, kurang bayar, atribusi, laporan & log', function () {
    [$kopi, , $mejaId, $kode] = siapkan();
    $rina = userBaru('waitress', 'Rina Tunai');
    $budi = userBaru('waitress', 'Budi Tunai');
    $kasir = userBaru('kasir', 'Sari Tunai');
    $admin = userBaru('admin', 'Admin Tunai');

    $lapAwal = status(api('GET', '/laporan/penjualan', [], $admin['token']), 200, 'laporan awal');
    $dashAdminAwal = status(api('GET', '/dashboard', [], $admin['token']), 200, 'dashboard admin awal');
    $dashKasirAwal = status(api('GET', '/dashboard', [], $kasir['token']), 200, 'dashboard kasir awal');

    // Pesanan baru belum ditugaskan: waitress & admin tidak boleh bayar
    $id = pelangganPesan($kode, [['menu_id' => $kopi, 'jumlah' => 2]])['id'];
    status(api('POST', "/pesanan/$id/bayar", ['bayar' => 50000], $rina['token']), 403, 'waitress bayar pesanan belum ditugaskan');
    status(api('POST', "/pesanan/$id/bayar", ['bayar' => 50000], $admin['token']), 403, 'admin bayar tunai ditolak');

    // Setelah diambil Rina tapi belum divalidasi: Rina ditolak 422, Budi ditolak 403
    status(api('POST', "/pesanan/$id/ambil", [], $rina['token']), 200, 'Rina ambil');
    status(api('POST', "/pesanan/$id/bayar", ['bayar' => 50000], $rina['token']), 422, 'bayar sebelum validasi ditolak');
    status(api('POST', "/pesanan/$id/bayar", ['bayar' => 50000], $budi['token']), 403, 'Budi bayar tugas Rina sebelum validasi');

    // Setelah divalidasi (menunggu_pembayaran): Budi & admin tetap 403; kurang bayar 422
    $k = status(api('POST', "/pesanan/$id/konfirmasi", [], $rina['token']), 200, 'Rina validasi');
    status(api('POST', "/pesanan/$id/bayar", ['bayar' => 50000], $budi['token']), 403, 'Budi bayar tugas Rina menunggu_pembayaran');
    status(api('POST', "/pesanan/$id/bayar", ['bayar' => 50000], $admin['token']), 403, 'admin bayar menunggu_pembayaran ditolak');
    status(api('POST', "/pesanan/$id/bayar", ['bayar' => 45000], $rina['token']), 422, 'waitress uang kurang ditolak');
    harus(Db::nilai('SELECT status FROM pesanan WHERE id = ?', [$id]) === 'menunggu_pembayaran', 'status tetap menunggu_pembayaran setelah uang kurang');

    // Rina konfirmasi tunai: lunas, kasir_id tetap null, atribusi & kembalian benar
    $b = status(api('POST', "/pesanan/$id/bayar", ['bayar' => 70000], $rina['token']), 200, 'Rina terima tunai');
    harus($b['status'] === 'lunas' && $b['metode_bayar'] === 'tunai', 'status lunas tunai');
    harus($b['bayar'] === 70000 && $b['kembalian'] === 20000 && $b['waktu_bayar'] !== null, 'nominal & kembalian benar');
    harus($b['kasir_id'] === null && $b['kasir'] === null, 'kasir_id tidak diisi id waitress');
    harus($b['waiter_id'] === $rina['id'] && !array_key_exists('kode_bayar', $b), 'waiter tetap tercatat tanpa kode_bayar');

    // Pembayaran ganda ditolak (waitress ulang, kasir, maupun QRIS)
    status(api('POST', "/pesanan/$id/bayar", ['bayar' => 70000], $rina['token']), 422, 'waitress bayar dua kali ditolak');
    status(api('POST', "/pesanan/$id/bayar", ['bayar' => 70000], $kasir['token']), 422, 'kasir bayar pesanan yang sudah dibayar waitress');
    status(api('POST', "/publik/bayar/{$k['kode_bayar']}"), 422, 'QRIS setelah tunai waitress ditolak');

    // Audit log akurat (bukan dilabeli Kasir) dan hanya satu baris konfirmasi_bayar
    $logs = Db::semua("SELECT user_id, keterangan FROM log_aktivitas WHERE pesanan_id = ? AND aksi = 'konfirmasi_bayar'", [$id]);
    harus(count($logs) === 1, 'hanya ada satu log konfirmasi_bayar');
    harus((int) $logs[0]['user_id'] === $rina['id'] && str_starts_with($logs[0]['keterangan'], 'Waitress Rina Tunai '), 'log mencatat Waitress, bukan Kasir');

    // Agregat admin & dashboard kasir: total pendapatan naik, tunai_shift kasir TIDAK naik
    $lapAkhir = status(api('GET', '/laporan/penjualan', [], $admin['token']), 200, 'laporan akhir');
    harus($lapAkhir['total_pendapatan'] - $lapAwal['total_pendapatan'] === 50000, 'laporan pendapatan admin bertambah 50.000');
    harus($lapAkhir['jumlah_transaksi'] - $lapAwal['jumlah_transaksi'] === 1, 'jumlah transaksi admin bertambah 1');
    $dashAdminAkhir = status(api('GET', '/dashboard', [], $admin['token']), 200, 'dashboard admin akhir');
    harus($dashAdminAkhir['pendapatan_hari_ini'] - $dashAdminAwal['pendapatan_hari_ini'] === 50000, 'pendapatan admin naik 50.000');
    $dashKasirAkhir = status(api('GET', '/dashboard', [], $kasir['token']), 200, 'dashboard kasir akhir');
    harus($dashKasirAkhir['pendapatan_hari_ini'] - $dashKasirAwal['pendapatan_hari_ini'] === 50000, 'pendapatan harian kasir naik 50.000');
    harus($dashKasirAkhir['tunai_shift'] === $dashKasirAwal['tunai_shift'], 'tunai_shift kasir tidak ikut bertambah untuk tunai waitress');

    // Masuk riwayat dengan metode tunai & kasir null
    $riwayat = array_column(status(api('GET', '/riwayat', [], $kasir['token']), 200, 'riwayat'), null, 'id');
    harus(isset($riwayat[$id]) && $riwayat[$id]['metode_bayar'] === 'tunai' && $riwayat[$id]['kasir_id'] === null, 'riwayat mencatat tunai tanpa kasir_id');

    // Pesanan yang sudah ada sebelumnya (menunggu_pembayaran langsung dari DB) juga bisa dibayar tunai oleh waitress pemilik
    $lamaId = Db::sisip('pesanan', [
        'kode_pesanan' => 'ORD-LAMA-' . acak(6), 'meja_id' => $mejaId, 'waiter_id' => $rina['id'],
        'tanggal' => sekarang(), 'waktu_konfirmasi' => sekarang(), 'status' => 'menunggu_pembayaran', 'total' => 25000,
    ]);
    $bLama = status(api('POST', "/pesanan/$lamaId/bayar", ['bayar' => 25000], $rina['token']), 200, 'bayar pesanan menunggu_pembayaran lama');
    harus($bLama['status'] === 'lunas' && $bLama['kembalian'] === 0 && $bLama['kasir_id'] === null, 'pesanan lama lunas dengan uang pas');

    // Antar tetap bekerja normal
    $antar = status(api('POST', "/pesanan/$id/antar", [], $rina['token']), 200, 'Rina antar pesanan tunai');
    harus($antar['status'] === 'disajikan', 'status disajikan setelah diantar');
});

uji('batal sebelum bayar mengosongkan meja', function () {
    [$kopi, , $mejaId, $kode] = siapkan();
    $kasir = userBaru('kasir');
    $id = pelangganPesan($kode, [['menu_id' => $kopi, 'jumlah' => 1]])['id'];
    $b = status(api('POST', "/pesanan/$id/batal", [], $kasir['token']), 200, 'batal');
    harus($b['status'] === 'batal' && Db::nilai('SELECT status FROM meja WHERE id = ?', [$mejaId]) === 'kosong', 'batal + meja kosong');
});

uji('menu habis ditolak, input pesanan divalidasi', function () {
    [$kopi, , , $kode] = siapkan();
    Db::ubah('menu', ['tersedia' => 0], $kopi);
    status(api('POST', "/publik/meja/$kode/pesanan", ['items' => [['menu_id' => $kopi, 'jumlah' => 1]]]), 422, 'menu habis');
    status(api('POST', "/publik/meja/$kode/pesanan", ['items' => []]), 422, 'tanpa item');
    status(api('POST', "/publik/meja/$kode/pesanan", ['items' => [['menu_id' => 999999, 'jumlah' => 1]]]), 422, 'menu tidak ada');
    status(api('POST', "/publik/meja/$kode/pesanan", ['items' => [['menu_id' => $kopi, 'jumlah' => 0]]]), 422, 'jumlah 0');
    $d = api('POST', "/publik/meja/$kode/pesanan", ['items' => [['menu_id' => "1 OR 1=1", 'jumlah' => 1]]]);
    status($d, 422, 'menu_id berisi SQL ditolak');
});

uji('admin: kelola user, kategori, menu, meja, QR baru', function () {
    [$kopi, , $mejaId, $kode] = siapkan();
    $a = userBaru('admin');
    $u = status(api('POST', '/users', ['nama' => 'Dewi', 'username' => 'uji_dewi', 'password' => '123456', 'role' => 'kasir'], $a['token']), 201, 'tambah user');
    harus(password_verify('123456', Db::nilai('SELECT password FROM users WHERE id = ?', [$u['id']])), 'password di-hash');
    status(api('POST', '/users', ['nama' => 'X', 'username' => 'uji_dewi', 'password' => '123456', 'role' => 'kasir'], $a['token']), 422, 'username kembar');
    status(api('POST', '/users', ['nama' => 'X', 'username' => 'uji_x', 'password' => '123', 'role' => 'kasir'], $a['token']), 422, 'password pendek');
    status(api('PUT', "/users/{$a['id']}", ['nama' => 'A', 'username' => $a['username'], 'role' => 'admin', 'aktif' => false], $a['token']), 422, 'nonaktifkan diri sendiri');
    status(api('DELETE', "/users/{$a['id']}", [], $a['token']), 422, 'hapus diri sendiri');

    $dewiToken = Auth::buatToken($u['id']);
    status(api('PUT', "/users/{$u['id']}", ['nama' => 'Dewi', 'username' => 'uji_dewi', 'role' => 'kasir', 'aktif' => false], $a['token']), 200, 'nonaktifkan Dewi');
    status(api('GET', '/me', [], $dewiToken), 401, 'sesi Dewi otomatis logout');

    $k = status(api('POST', '/kategori', ['nama_kategori' => 'Dessert'], $a['token']), 201, 'tambah kategori');
    status(api('PUT', "/kategori/{$k['id']}", ['nama_kategori' => 'Penutup'], $a['token']), 200, 'ubah kategori');
    status(api('POST', '/menu', ['kategori_id' => 999999, 'nama_menu' => 'X', 'harga' => 1], $a['token']), 422, 'kategori tidak ada');
    status(api('POST', '/menu', ['kategori_id' => $k['id'], 'nama_menu' => 'X'], $a['token']), 422, 'harga kosong');
    $m = status(api('POST', '/menu', ['kategori_id' => $k['id'], 'nama_menu' => 'Puding', 'harga' => 9000], $a['token']), 201, 'tambah menu');
    harus($m['kategori']['nama_kategori'] === 'Penutup' && $m['tersedia'] === true, 'menu baru dengan kategori');
    status(api('DELETE', "/kategori/{$k['id']}", [], $a['token']), 409, 'hapus kategori yang masih dipakai');
    status(api('DELETE', "/menu/{$m['id']}", [], $a['token']), 200, 'hapus menu');

    status(api('POST', '/meja', ['nomor_meja' => Db::nilai('SELECT nomor_meja FROM meja WHERE id = ?', [$mejaId])], $a['token']), 422, 'nomor meja kembar');
    $baru = status(api('POST', "/meja/$mejaId/qr-baru", [], $a['token']), 200, 'QR baru')['kode_qr'];
    harus($baru !== $kode, 'kode QR berubah');
    status(api('GET', "/publik/meja/$kode"), 404, 'QR lama tidak berlaku');
});

/** Sisipkan pesanan langsung ke database (untuk uji bonus), status & waktu bisa diatur. */
function pesananUji(int $mejaId, int $waiterId, int $total, string $status, ?string $antar, ?string $bayar = 'x'): int
{
    $waktu = $antar ?? sekarang();

    return Db::sisip('pesanan', [
        'kode_pesanan' => 'UJI-' . acak(10), 'meja_id' => $mejaId, 'waiter_id' => $waiterId, 'tanggal' => $waktu,
        'status' => $status, 'total' => $total, 'waktu_bayar' => $bayar === null ? null : $waktu, 'waktu_antar' => $antar,
    ]);
}

uji('bonus: persen per tier dan pembulatan rupiah', function () {
    foreach ([1 => 1, 5 => 1, 6 => 2, 10 => 2, 11 => 3, 50 => 3] as $ke => $persen) {
        harus(persenBonus($ke) === $persen, "pesanan ke-$ke harus $persen%");
    }
    harus(nilaiBonus(12345, 1) === 123 && nilaiBonus(12350, 1) === 124, '1%: 123,45 -> 123; 123,5 -> 124');
    harus(nilaiBonus(12345, 11) === 370 && nilaiBonus(0, 1) === 0, '3%: 370,35 -> 370; nilai 0 -> 0');
});

uji('bonus: batas tier 5/6 dan 10/11, tidak retroaktif, pengecualian, reset harian', function () {
    [, , $mejaId] = siapkan();
    $rina = userBaru('waitress', 'Rina Bonus');
    $budi = userBaru('waitress', 'Budi Bonus');
    $admin = userBaru('admin');
    $hari = hariIni();
    $kemarin = date('Y-m-d', strtotime('-1 day'));

    // Pesanan dengan waktu antar sama: urutan ditentukan id. 12 x 10.000.
    for ($i = 1; $i <= 12; $i++) {
        pesananUji($mejaId, $rina['id'], 10000, 'disajikan', "$hari 00:00:01");
    }
    // Tidak dihitung: batal, lunas belum diantar, disajikan tanpa waktu bayar, milik waitress lain.
    pesananUji($mejaId, $rina['id'], 999999, 'batal', null, null);
    pesananUji($mejaId, $rina['id'], 999999, 'lunas', null);
    pesananUji($mejaId, $rina['id'], 999999, 'disajikan', "$hari 00:00:02", null);
    pesananUji($mejaId, $budi['id'], 40000, 'disajikan', "$hari 00:00:03");
    // Kemarin 5 pesanan: tier hari ini tetap mulai dari 1%.
    for ($i = 1; $i <= 5; $i++) {
        pesananUji($mejaId, $rina['id'], 20000, 'disajikan', "$kemarin 12:00:00");
    }

    // 5 x 100 + 5 x 200 + 2 x 300 = 2.100 (bukan 12 x 300: tidak retroaktif).
    $d = status(api('GET', '/dashboard', [], $rina['token']), 200, 'dashboard Rina')['bonus'];
    harus($d['pesanan_disajikan'] === 12 && $d['nilai_pesanan'] === 120000 && $d['bonus'] === 2100, 'bonus hari ini Rina 2.100: ' . json_encode($d));
    harus($d['pesanan_berikutnya_ke'] === 13 && $d['persen_berikutnya'] === 3 && $d['tier_berikutnya'] === null, 'sudah tier tertinggi');
    harus(count($d['aturan']) === 3 && str_contains($d['keterangan'], 'estimasi'), 'aturan ikut dikirim');

    $b = status(api('GET', '/dashboard', [], $budi['token']), 200, 'dashboard Budi')['bonus'];
    harus($b['bonus'] === 400 && $b['pesanan_disajikan'] === 1, 'Budi hanya melihat bonusnya sendiri (1% x 40.000)');
    harus($b['tier_berikutnya'] === ['mulai_pesanan_ke' => 6, 'persen' => 2], 'info tier berikutnya');

    // Batas tepat: pesanan ke-5 masih 1%, ke-6 sudah 2%; ke-10 masih 2%, ke-11 sudah 3%.
    $rekap = fn ($dari, $sampai) => array_column(
        status(api('GET', "/laporan/penjualan?dari=$dari&sampai=$sampai", [], $admin['token']), 200, 'laporan')['bonus_waitress'], null, 'waiter_id');
    harus(rekapBonus($hari, $hari, $rina['id'])[$rina['id']]['bonus'] === 2100, 'rekap fungsi sama dengan dashboard');
    $hariIni = $rekap($hari, $hari);
    harus($hariIni[$rina['id']]['bonus'] === 2100 && $hariIni[$budi['id']]['bonus'] === 400, 'rekap admin hari ini per waitress');
    // Kemarin 5 x 1% x 20.000 = 1.000; dua hari = 3.100 (bukan 17 pesanan berurutan).
    harus($rekap($kemarin, $kemarin)[$rina['id']]['bonus'] === 1000, 'rekap kemarin 1.000');
    $dua = $rekap($kemarin, $hari)[$rina['id']];
    harus($dua['bonus'] === 3100 && $dua['pesanan_disajikan'] === 17, 'periode 2 hari: tier reset harian, 3.100');

    // Bonus tidak mengubah tagihan.
    harus((int) Db::nilai('SELECT SUM(total) FROM pesanan WHERE waiter_id = ? AND status = ?', [$rina['id'], 'disajikan']) === 120000 + 100000 + 999999,
        'total pesanan tidak berubah');
    status(api('GET', '/laporan/penjualan', [], $rina['token']), 403, 'waitress tidak bisa melihat rekap semua waitress');
});

uji('otorisasi detail pesanan per role dan kepemilikan', function () {
    [$kopi, $teh, , $kode] = siapkan();
    $rina = userBaru('waitress', 'Rina Auth');
    $budi = userBaru('waitress', 'Budi Auth');
    $kasir = userBaru('kasir', 'Kasir Auth');
    $admin = userBaru('admin', 'Admin Auth');

    // Pesanan baru belum ditugaskan: kedua waitress boleh melihat detailnya untuk diambil, tanpa kode_bayar/token.
    $p = pelangganPesan($kode, [['menu_id' => $kopi, 'jumlah' => 1], ['menu_id' => $teh, 'jumlah' => 1]]);
    $id = $p['id'];
    foreach ([$rina, $budi, $kasir, $admin] as $u) {
        $d = status(api('GET', "/pesanan/$id", [], $u['token']), 200, "lihat pesanan baru ({$u['nama']})");
        harus(count($d['detail']) === 2 && !array_key_exists('kode_bayar', $d) && !array_key_exists('token', $d),
            "detail pesanan baru aman untuk {$u['nama']}");
    }

    // Rina mengambil tugas: Rina/kasir/admin boleh melihat detail; Budi ditolak 403.
    status(api('POST', "/pesanan/$id/ambil", [], $rina['token']), 200, 'Rina ambil pesanan');
    $dRina = status(api('GET', "/pesanan/$id", [], $rina['token']), 200, 'Rina lihat tugasnya sebelum validasi');
    harus(!array_key_exists('kode_bayar', $dRina) && !array_key_exists('token', $dRina), 'belum ada kode_bayar sebelum validasi');
    status(api('GET', "/pesanan/$id", [], $budi['token']), 403, 'Budi dilarang melihat detail tugas Rina');
    $dKasir = status(api('GET', "/pesanan/$id", [], $kasir['token']), 200, 'kasir lihat detail pesanan');
    $dAdmin = status(api('GET', "/pesanan/$id", [], $admin['token']), 200, 'admin lihat detail pesanan');
    harus(!array_key_exists('kode_bayar', $dKasir) && !array_key_exists('kode_bayar', $dAdmin), 'kasir & admin tidak menerima kode_bayar');

    // Setelah divalidasi: hanya waitress pemilik tugas menerima kode_bayar (untuk QR tablet); kasir/admin hanya detail; Budi ditolak 403.
    $k = status(api('POST', "/pesanan/$id/konfirmasi", [], $rina['token']), 200, 'Rina validasi');
    $dRinaBayar = status(api('GET', "/pesanan/$id", [], $rina['token']), 200, 'Rina lihat tugasnya saat menunggu_pembayaran');
    harus(($dRinaBayar['kode_bayar'] ?? null) === $k['kode_bayar'] && !array_key_exists('token', $dRinaBayar),
        'waitress pemilik menerima kode_bayar saat menunggu_pembayaran');
    $daftarRina = array_column(status(api('GET', '/pesanan', [], $rina['token']), 200, 'daftar Rina'), null, 'id');
    harus(($daftarRina[$id]['kode_bayar'] ?? null) === $k['kode_bayar'], 'daftar waitress memuat kode_bayar untuk tugas menunggu_pembayaran');

    status(api('GET', "/pesanan/$id", [], $budi['token']), 403, 'Budi dilarang melihat detail & kode_bayar tugas Rina');
    foreach ([$kasir, $admin] as $u) {
        $d = status(api('GET', "/pesanan/$id", [], $u['token']), 200, "lihat menunggu_pembayaran ({$u['nama']})");
        harus(count($d['detail']) === 2 && !array_key_exists('kode_bayar', $d) && !array_key_exists('token', $d),
            "{$u['nama']} tidak menerima kode_bayar pada detail");
        $daftar = array_column(status(api('GET', '/pesanan', [], $u['token']), 200, "daftar ({$u['nama']})"), null, 'id');
        harus(isset($daftar[$id]) && !array_key_exists('kode_bayar', $daftar[$id]) && !array_key_exists('token', $daftar[$id]),
            "{$u['nama']} tidak menerima kode_bayar pada daftar");
    }

    // Setelah dibayar & diantar: Rina masih bisa memantau status tugasnya (QR dialog) tanpa kode_bayar; Budi tetap 403; kasir/admin boleh lihat riwayat.
    status(api('POST', "/publik/bayar/{$k['kode_bayar']}"), 200, 'bayar QR');
    $dRinaLunas = status(api('GET', "/pesanan/$id", [], $rina['token']), 200, 'Rina pantau pesanan lunas');
    harus($dRinaLunas['status'] === 'lunas' && !array_key_exists('kode_bayar', $dRinaLunas), 'kode_bayar tidak muncul lagi setelah lunas');
    status(api('GET', "/pesanan/$id", [], $budi['token']), 403, 'Budi tetap dilarang melihat pesanan lunas milik Rina');

    status(api('POST', "/pesanan/$id/antar", [], $rina['token']), 200, 'Rina antar');
    $dRinaSaji = status(api('GET', "/pesanan/$id", [], $rina['token']), 200, 'Rina lihat pesanan disajikan');
    harus($dRinaSaji['status'] === 'disajikan' && !array_key_exists('kode_bayar', $dRinaSaji), 'kode_bayar tidak muncul setelah disajikan');
    status(api('GET', "/pesanan/$id", [], $budi['token']), 403, 'Budi dilarang melihat pesanan disajikan milik Rina');
    foreach ([$kasir, $admin] as $u) {
        $d = status(api('GET', "/pesanan/$id", [], $u['token']), 200, "riwayat detail ({$u['nama']})");
        harus($d['status'] === 'disajikan' && count($d['detail']) === 2 && !array_key_exists('kode_bayar', $d),
            "{$u['nama']} bisa melihat detail riwayat tanpa kode_bayar");
    }

    // Pesanan tanpa waitress yang sudah dibatalkan kasir: waitress tidak boleh lagi melihat detailnya.
    $batalId = pelangganPesan($kode, [['menu_id' => $teh, 'jumlah' => 1]])['id'];
    status(api('POST', "/pesanan/$batalId/batal", [], $kasir['token']), 200, 'kasir batalkan pesanan belum ditugaskan');
    status(api('GET', "/pesanan/$batalId", [], $rina['token']), 403, 'waitress dilarang melihat pesanan batal tanpa waitress');
    status(api('GET', "/pesanan/$batalId", [], $kasir['token']), 200, 'kasir boleh melihat pesanan batal');
});

uji('log aktivitas: paginasi & filter', function () {
    $a = userBaru('admin');
    $d = status(api('GET', "/log-aktivitas?user_id={$a['id']}", [], $a['token']), 200, 'log');
    harus(isset($d['current_page'], $d['last_page'], $d['data']), 'format paginasi');
    status(api('GET', '/log-aktivitas?dari=bukan-tanggal', [], $a['token']), 422, 'tanggal salah');
});

Db::pdo()->rollBack();
$total = $lulus + count($gagal);
echo "\n" . ($gagal ? "GAGAL: " . count($gagal) . " dari $total test" : "Semua $total test lulus") . " (data uji di-rollback)\n";
exit($gagal ? 1 : 0);
