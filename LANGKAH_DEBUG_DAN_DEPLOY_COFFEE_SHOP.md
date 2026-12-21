# Coffee Shop: dari debug lokal ke deploy terpisah

Panduan ini memakai Laragon di Windows untuk pengembangan lokal dan server Ubuntu yang sudah menjalankan Caddy serta PHP-FPM untuk situs live.

| Bagian | Saat debug di laptop | Saat live di server |
| --- | --- | --- |
| Flutter | Kode di `aplikasi_coffeeshop_ahmadyusuf/lib/`, dibuka lewat `flutter run` | Hasil build di `/home/ubuntu/www/resto/` |
| API PHP | `C:\laragon\www\resto-api\` | `/home/ubuntu/pem3_uas/backend/`. Caddy mengarah ke `public/index.php` |
| Database | MySQL/MariaDB lokal dari Laragon | MariaDB server dengan konfigurasi di `backend/.env` server |

## 1. Jalankan debug lokal

1. Salin folder `backend` dari repo ke `C:\laragon\www\resto-api`.
2. Buka Laragon dan klik **Start All** untuk menjalankan Apache dan MySQL/MariaDB.
3. Di Terminal Laragon, siapkan database **lokal**.

   ```bat
   cd C:\laragon\www\resto-api
   php setup.php
   ```

4. Buka terminal lain dari root repo di laptop, lalu jalankan Flutter.

   ```bash
   cd aplikasi_coffeeshop_ahmadyusuf
   flutter pub get
   flutter run -d chrome --web-port 8080
   ```

Buka `http://localhost:8080`. Flutter debug otomatis menghubungi `http://localhost/resto-api/api`. Kalau nama folder atau host PHP berbeda, beri `--dart-define=API_BASE=http://resto-api.test/api` sesuai alamat lokalmu.

Kalau kamu mengedit PHP di repo, salin lagi file yang diubah ke folder Laragon sebelum menguji. Kalau mengedit langsung di Laragon, salin perubahan kembali ke repo sebelum commit. Simpan `.env` laptop dan server di tempat masing-masing.

## 2. Pilih bagian yang perlu di-deploy

| Perubahan | Yang perlu diterbitkan |
| --- | --- |
| Tampilan, widget, atau logika Dart saja | Flutter |
| Handler atau aturan PHP, dengan kontrak API yang sama | PHP |
| Endpoint baru atau perubahan kolom JSON yang dibutuhkan Flutter | PHP terlebih dahulu jika versi lama Flutter masih kompatibel, lalu Flutter |
| Perubahan tabel atau kolom database | Migrasi database yang diuji secara lokal, lalu PHP dan Flutter sesuai ketergantungannya |

Kontrak API mencakup URL, metode HTTP, field yang dikirim dan bentuk respons. Kalau PHP baru dan Flutter lama belum bisa bekerja bersama, siapkan perubahan yang kompatibel atau jadwalkan rilis kedua bagian dalam satu jendela pemeliharaan.

## 3. Siapkan versi dari laptop

Jalankan pengecekan untuk bagian yang diubah.

```bash
# Dari folder Flutter
flutter analyze
flutter test
```

```bat
:: Di Terminal Laragon pada folder backend lokal
php tests/uji_api.php
```

Commit file yang relevan dan push ke branch yang dipakai untuk rilis. Catat hash commit yang sudah diuji. Jangan masukkan `.env`, database lokal, atau folder `build/` ke Git.

## 4. Deploy Flutter saja

Jalankan di server lewat SSH sebagai pengguna `ubuntu`:

```bash
cd /home/ubuntu/pem3_uas
git status --short
git fetch origin
```

Cek status sebelum mengambil perubahan. Jika ada edit lokal di folder Flutter, simpan atau commit dulu agar tidak tertimpa. Ganti `HASH_COMMIT` dengan hash yang sudah diuji, lalu ambil **hanya** kode Flutter:

```bash
git restore --source=HASH_COMMIT --worktree -- aplikasi_coffeeshop_ahmadyusuf/
bash deploy/redeploy.sh
```

Skrip melaksanakan pemeriksaan backend yang sedang ada di server, membuat `flutter build web --release --wasm`, lalu menyalin hasilnya dari `build/web/` ke `/home/ubuntu/www/resto/`. Skrip ini tidak mengambil atau mengganti kode PHP. Opsi `SKIP_BUILD=1` hanya cocok jika `build/web/` sudah berisi hasil build rilis yang ingin dipasang.

Build web rilis memakai `/api` pada domain yang sama. Biarkan alamat API bawaan untuk server ini. Alamat debug Laragon dibuat untuk laptop.

Buka [situs live](https://resto.ysfdev.my.id/) dan cek layar yang berubah. Kalau masih terlihat versi sebelumnya, coba hard refresh. Pastikan halaman bisa mengambil data API.

## 5. Deploy PHP saja

Caddy membaca PHP dari repo server. Perubahan di folder tersebut langsung menjadi bagian dari aplikasi live, jadi selesaikan pengujian lokal dulu. Jalankan di server:

```bash
cd /home/ubuntu/pem3_uas
git status --short
git fetch origin
git show --stat HASH_COMMIT
```

Periksa daftar perubahannya. Simpan edit lokal yang belum dicatat sebelum memakai `git restore`. Untuk contoh perubahan **hanya di handler bonus**, simpan salinan file aktif dan ambil versi yang sudah diuji:

```bash
backup_dir=$(mktemp -d "$HOME/resto-php-backup-XXXXXXXX")
cp backend/src/handler/bonus.php "$backup_dir/"
git show HASH_COMMIT:backend/src/handler/bonus.php > "$backup_dir/bonus-baru.php"
php -l "$backup_dir/bonus-baru.php"

# Jalankan setelah lint sukses
git restore --source=HASH_COMMIT --worktree -- backend/src/handler/bonus.php
```

Ganti path contoh dengan file yang benar. Kalau beberapa file PHP saling bergantung, siapkan dan cek semuanya, lalu terapkan bersama dalam satu rilis. Gunakan salinan cadangan atau commit versi sebelumnya untuk mengembalikan file yang sama jika perlu.

Untuk perubahan kode biasa, tidak perlu menjalankan build Flutter atau mengubah Caddy. Kalau PHP-FPM masih membaca kode lama karena OPcache, periksa konfigurasi cache dan lakukan reload PHP-FPM jika memang diperlukan.

Uji respons API publik secara baca saja memakai kode meja yang benar dari **Admin → QR Meja**:

```bash
curl -fsS 'https://resto.ysfdev.my.id/api/publik/meja/KODE_MEJA'
```

Respons yang berhasil memuat nomor meja, kategori, dan menu. Untuk perubahan khusus staf, buka layar terkait dan utamakan pengecekan baca saja agar tidak menambah pesanan atau mengubah pembayaran live.

## 6. Kalau database ikut berubah

Siapkan SQL migrasi tersendiri, cek pada salinan database lokal, lalu buat backup database server sebelum menerapkan migrasi. Gunakan perubahan yang kompatibel dengan aplikasi yang masih berjalan jika rilisnya bertahap. Perintah `php setup.php --reset` dan data `seed.sql` ditujukan untuk menyiapkan ulang data demo, jadi jangan jalankan keduanya di database live.

## 7. Catat versi yang dipasang

Catat hash Flutter dan PHP setelah tiap rilis. Deploy parsial lewat `git restore --worktree` bisa membuat `git status` menampilkan file yang berbeda dari `HEAD` milik checkout server. Hash yang dicatat menunjukkan versi masing-masing bagian dengan lebih jelas. Hindari `git pull` rutin pada checkout live saat kedua bagian sengaja berada di versi berbeda.

Contoh pemilihan:

- Ubah teks di layar menu → tes lokal → deploy Flutter.
- Ubah persentase di `bonus.php` dan respons tetap sama → tes lokal → deploy PHP.
- Tambah field laporan baru → pastikan respons baru masih bisa dibaca Flutter lama → deploy PHP → deploy Flutter.
