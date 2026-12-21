# Panduan memahami kode aplikasi Coffee Shop

Panduan ini dibuat untuk memahami proyek dari gambaran besar sampai bisa menjelaskan alur kodenya saat UAS. Tidak perlu menghafal seluruh baris. Targetnya: tahu fungsi tiap bagian, bisa mengikuti data, dan bisa menunjukkan file yang relevan.

## 1. Gambaran besar

Aplikasi ini membantu pelanggan memesan melalui QR meja. Kasir menugaskan waitress, waitress memvalidasi pesanan, pembayaran diproses, lalu pesanan diantar. Admin mengelola data dan melihat laporan.

```text
Pengguna → Flutter (tampilan dan controller) → HTTP/JSON → API PHP → MySQL/MariaDB
Pengguna ← Flutter memperbarui tampilan     ← respons JSON ← hasil database
```

- **Frontend Flutter/Dart**: tampilan, tombol, navigasi, dan penyimpanan sementara kondisi layar. Folder `aplikasi_coffeeshop_ahmadyusuf/`.
- **Backend PHP**: menerima permintaan, memeriksa akses dan aturan bisnis, membaca atau menyimpan data. Folder `backend/`.
- **Database**: menyimpan user, menu, meja, pesanan, dan data terkait. Struktur ada di `backend/schema.sql`.
- **Deploy**: skrip untuk menyiapkan server dan memperbarui aplikasi, di `deploy/`.
- **Dokumen**: analisis, diagram, PRD, dan screenshot di `dokumen/`.

Istilah yang perlu dipahami: **HTTP** adalah cara aplikasi meminta data ke server; **API** adalah pintu komunikasi yang disediakan server; **JSON** adalah format data yang dipertukarkan; **endpoint** adalah alamat untuk suatu operasi; **role** menentukan hak akses.

## 2. Kenali alur bisnis dulu

1. Admin menyiapkan kategori, menu, dan meja; QR mengarah ke meja tertentu.
2. Pelanggan membuka QR, memilih menu, dan mengirim pesanan.
3. Kasir melihat pesanan dan menugaskan waitress.
4. Waitress menangani dan mengonfirmasi pesanan, kemudian menampilkan QR pembayaran atau menerima uang tunai untuk diserahkan ke kasir.
5. Pembayaran QR pada mode demo disimulasikan; pembayaran tunai dikonfirmasi kasir.
6. Setelah lunas, waitress mengantar pesanan. Admin dapat melihat laporan dan estimasi bonus waitress.

Untuk detail tindakan dan pembatasannya, lihat `backend/src/rute.php`, `backend/src/handler/publik.php`, dan `backend/src/handler/pesanan.php`. Jangan menganggap simulasi QR sebagai integrasi pembayaran sungguhan.

## 3. Peta folder Flutter

Baca dari atas ke bawah, lalu gunakan daftar ini sebagai peta ketika mengikuti fitur:

| Lokasi | Fungsi | Contoh |
|---|---|---|
| `lib/main.dart` | Titik awal, memasang provider, menentukan halaman awal berdasarkan QR atau sesi | `AplikasiCoffeeShop`, `_halamanAwal`, `AuthGate` |
| `lib/routes.dart` | Navigasi dan pemeriksaan akses halaman staf | route admin, kasir, waitress |
| `lib/views/` | Tampilan dan interaksi pengguna | `pelanggan/menu_pelanggan_view.dart` |
| `lib/controllers/` | Mengelola keadaan dan tindakan fitur, lalu memanggil API | `pelanggan_controller.dart` |
| `lib/services/api_service.dart` | Mengirim HTTP, menyertakan token, membaca JSON dan error | `get`, `post`, `_kirim` |
| `lib/models/` | Bentuk data dalam Dart | `pesanan.dart`, `menu.dart`, `user.dart` |
| `lib/widgets/` | Komponen tampilan yang digunakan kembali | `menu_card.dart`, `kartu_bonus.dart` |
| `lib/config/api_config.dart` | Menentukan alamat API | `API_BASE` |
| `lib/ui.dart` | Kumpulan komponen/konfigurasi antarmuka | lihat isi file |

**Cara membaca Flutter:** cari tombol di `views`, ikuti fungsi yang dipanggil ke `controllers`, cari pemanggilan `ApiService`, lalu cocokkan endpoint di backend. `Provider` membantu widget mengakses controller; `ChangeNotifier` memberi tahu tampilan ketika keadaan berubah. `async`/`await` menunggu pekerjaan seperti request tanpa menghentikan antarmuka.

## 4. Peta backend dan database

| Lokasi | Fungsi |
|---|---|
| `backend/public/index.php` | Pintu masuk request API |
| `backend/src/bootstrap.php` | Memuat bagian yang diperlukan aplikasi |
| `backend/src/rute.php` | Mendaftarkan metode HTTP, endpoint, handler, dan role yang boleh mengakses |
| `backend/src/App.php` | Mencocokkan request dengan rute dan menangani akses |
| `backend/src/handler/` | Fungsi yang menjalankan fitur: `publik.php`, `pesanan.php`, `auth.php`, `master.php`, `laporan.php`, `bonus.php` |
| `backend/src/Db.php` | Akses database dan transaksi |
| `backend/src/Auth.php` | Autentikasi token |
| `backend/src/Validasi.php` | Validasi input |
| `backend/src/Format.php` | Membentuk data respons |
| `backend/schema.sql` | Definisi tabel dan relasinya |
| `backend/seed.sql` | Data awal/demo |
| `backend/tests/uji_api.php` | Pengujian API |

Di database, `pesanan` menyimpan informasi utama pesanan, sementara `detail_pesanan` menyimpan item-itemnya. `menu` berhubungan dengan `kategori`; pesanan berhubungan dengan `meja` dan dapat ditugaskan kepada user waitress. Periksa kolom dan foreign key di `schema.sql` untuk melihat hubungan persisnya.

`GET` biasanya membaca data, `POST` membuat data atau menjalankan tindakan, `PUT` memperbarui, dan `DELETE` menghapus. Backend tetap memeriksa role: menyembunyikan tombol di frontend saja tidak cukup untuk membatasi akses.

## 5. Praktik utama: ikuti satu pesanan dari awal sampai akhir

Buka file-file ini berdampingan di editor. Gunakan pencarian teks untuk mencari nama fungsi; baca sedikit demi sedikit, bukan seluruh file sekaligus.

1. **QR dan halaman awal:** di `lib/main.dart`, cari `_halamanAwal`. Amati parameter `meja` dan `bayar`, lalu halaman yang dibuka untuk masing-masing.
2. **Menu dan keranjang:** baca `lib/views/pelanggan/menu_pelanggan_view.dart`, `lib/controllers/pelanggan_controller.dart`, dan `lib/controllers/keranjang.dart`. Temukan di mana menu dimuat, item dipilih, dan pesanan dikirim.
3. **Request:** di `PelangganController`, cari `muatMenu` dan `kirim`. Catat endpoint dan data yang dikirim; lihat bagaimana `lib/services/api_service.dart` membuat request dan membaca respons.
4. **Router PHP:** buka `backend/src/rute.php`. Cari `/publik/meja/{kode}` dan `/publik/meja/{kode}/pesanan`; perhatikan metode dan nama handler-nya.
5. **Logika server:** buka `backend/src/handler/publik.php` dan cari `publikMenu` serta `publikPesan`. Ikuti validasi dan penyimpanan sampai tabel yang terlibat di `schema.sql`. Periksa juga fungsi pendukung di `handler/pesanan.php` saat dipanggil.
6. **Tugas staf:** mulai dari `rute.php`, cari `tugaskan`, `ambil`, `konfirmasi`, `bayar`, dan `antar`. Ikuti masing-masing ke handler dan layar/controller yang memanggil endpoint tersebut. Perhatikan role serta syarat statusnya.
7. **Respons ke layar:** cari bagaimana `PelangganController` memperbarui status dan bagaimana `views/pelanggan/status_pesanan_view.dart` menampilkan hasilnya.

Untuk setiap langkah, tulis empat jawaban: **siapa yang bertindak, data apa yang dikirim, aturan apa yang diperiksa, dan apa yang berubah**. Jika ada kode yang belum dipahami, ikuti nama fungsi yang dipanggil satu per satu.

## 6. Login, sesi, dan hak akses

1. Mulai dari `lib/views/auth/login_view.dart` dan ikuti aksinya ke `lib/controllers/auth_controller.dart`.
2. Lihat request login melalui `ApiService`, lalu cari `POST /login` di `backend/src/rute.php` dan fungsi `login` di `handler/auth.php`.
3. Baca `pulihkanSesi()` di controller dan `AuthGate` di `main.dart`: aplikasi menunggu pemeriksaan sesi sebelum menentukan layar staf.
4. Baca `routes.dart` untuk melihat penjagaan halaman. Bandingkan dengan daftar role pada endpoint backend.
5. Ikuti penggunaan token melalui `backend/src/Auth.php` dan header `Authorization` di `ApiService`.

Latihan penjelasan: “Mengapa refresh dulu bisa memunculkan akses ditolak?” Cari bagian yang menunggu pemeriksaan sesi pada `routes.dart`. Jelaskan bahwa role belum bisa diputuskan sebelum pemulihan sesi selesai.

## 7. Bonus waitress: contoh aturan bisnis

Buka `backend/src/handler/bonus.php`, lalu cari `BONUS_TIER`, `persenBonus`, `nilaiBonus`, `rekapBonus`, dan `bonusHariIni`. Selanjutnya cari pemakaiannya di handler dashboard/laporan dan `lib/widgets/kartu_bonus.dart`.

- Per waitress, per hari, berdasarkan waktu antar; hanya pesanan lunas dan sudah disajikan yang masuk.
- Pesanan ke-1 sampai 5: **1%** dari nilai masing-masing pesanan; ke-6 sampai 10: **2%**; ke-11 dan seterusnya: **3%**.
- Tier berlaku untuk pesanan pada urutannya, tidak berlaku mundur; mulai lagi tiap hari. Hasilnya estimasi dan tidak dibayarkan otomatis.
- Contoh: lima pesanan pertama masing-masing Rp20.000 menghasilkan 5 × Rp200 = Rp1.000; pesanan keenam Rp20.000 menambah Rp400. Total estimasi Rp1.400.

Latihan: tunjukkan bagaimana kode menghitung urutan, persentase, dan pembulatan rupiah per pesanan.

## 8. Cara praktik tanpa merusak data

Gunakan lingkungan lokal dan database demo, bukan server live, untuk mencoba perubahan dan membuat pesanan latihan. Petunjuk lengkap ada di `backend/README.md`. Ringkasnya, pada Laragon dengan PHP, MySQL/MariaDB, dan Flutter terpasang:

```bash
# Di Terminal Laragon, setelah menyalin backend ke C:\laragon\www\resto-api
cd C:\laragon\www\resto-api
php setup.php

# Di terminal lain, pada folder Flutter proyek
cd aplikasi_coffeeshop_ahmadyusuf
flutter pub get
flutter run -d chrome --web-port 8080
```

`setup.php` menyiapkan konfigurasi dan data demo sesuai petunjuk README. Jangan jalankan opsi `--reset` pada database yang berisi data yang ingin disimpan: opsi itu mengulang database. Gunakan QR dari setup atau menu admin untuk mencoba alur pelanggan.

Latihan yang disarankan:

1. Jalankan aplikasi, login sebagai masing-masing role demo sesuai README, dan catat menu yang tersedia.
2. Buka QR meja, buat satu pesanan lokal, tugaskan, konfirmasi, bayar dalam mode simulasi, lalu antarkan. Catat perubahan di tiap layar.
3. Cari endpoint untuk setiap tindakan di `rute.php`, lalu cocokkan dengan controller dan handler.
4. Ubah teks kecil di lingkungan lokal, lihat hasilnya, dan kembalikan setelah memahami letaknya.
5. Jalankan pemeriksaan berikut dari folder masing-masing:

```bash
# Folder aplikasi_coffeeshop_ahmadyusuf
flutter analyze
flutter test

# Folder backend, dengan database uji lokal yang telah disiapkan
php tests/uji_api.php
```

Tes membantu memeriksa perilaku yang diuji, tetapi hasil lulus tidak membuktikan semua kemungkinan bebas bug. Baca isi tes untuk mengetahui cakupannya.

## 9. Urutan belajar yang enak

Sesuaikan durasi dengan waktu yang tersedia; tiap sesi selesai kalau kamu bisa menjelaskan kembali tanpa membaca catatan.

| Sesi | Fokus | Hasil yang harus bisa dijelaskan |
|---|---|---|
| 1 | Coba aplikasi dan peran pengguna | Alur pelanggan sampai pesanan diantar |
| 2 | Struktur folder dan `main.dart` | Fungsi frontend, backend, database, QR, dan halaman awal |
| 3 | Menu, keranjang, dan API | Perjalanan data dari tombol ke respons server |
| 4 | PHP, rute, dan database | Endpoint, handler, validasi, tabel pesanan/detail |
| 5 | Login dan role | Token, pemulihan sesi, dan pembatasan akses |
| 6 | Pembayaran, status, dan bonus | Peran kasir/waitress serta cara menghitung bonus |
| 7 | Latihan demo dan tes | Menunjukkan file relevan dan menjawab pertanyaan dasar |

Metode tiap sesi: **coba fitur → cari tombol → ikuti controller → cari endpoint → baca handler/database → jelaskan ulang**. Buat catatan pendek dengan bahasamu sendiri dan ulangi langkah yang masih membingungkan.

## 10. Latihan pertanyaan dosen

1. **Apa fungsi aplikasi ini?** Jelaskan alur pemesanan QR dan peran pelanggan, waitress, kasir, serta admin.
2. **Mengapa memakai Flutter dan PHP?** Flutter membuat antarmuka; PHP menyediakan API dan logika bisnis; database menyimpan data.
3. **Bagaimana Flutter berkomunikasi dengan PHP?** Melalui request HTTP dan respons JSON; tunjukkan `ApiService` dan sebuah endpoint di `rute.php`.
4. **Apa bedanya view, controller, dan model?** View menampilkan data dan menerima interaksi; controller mengelola keadaan/tindakan; model merepresentasikan data.
5. **Bagaimana akses dibatasi?** Tunjukkan pemeriksaan sesi/role pada route Flutter dan pemeriksaan role di backend.
6. **Bagaimana pesanan disimpan?** Tunjukkan `pesanan`, `detail_pesanan`, dan handler yang membuatnya.
7. **Bagaimana bonus bekerja?** Jelaskan tier harian per pesanan dan syarat lunas serta disajikan; tunjukkan `bonus.php`.
8. **Apakah pembayaran QR sudah transaksi nyata?** Jelaskan mode yang sedang digunakan berdasarkan konfigurasi; mode `simulasi` bukan pembayaran nyata.
9. **Bagaimana menguji aplikasi?** Jelaskan `flutter analyze`, `flutter test`, tes API, dan praktik alur manual lokal.
10. **Apa keterbatasannya?** Contohnya bonus masih estimasi dan mode pembayaran demo adalah simulasi. Sebutkan hanya yang kamu sudah cek sendiri.

## 11. Checklist sebelum presentasi

- [ ] Bisa menjelaskan diagram besar tanpa membaca teks.
- [ ] Bisa mendemokan satu pesanan dari QR sampai diantar.
- [ ] Bisa menemukan view, controller, endpoint, handler, dan tabel untuk pesanan.
- [ ] Bisa menjelaskan role dan pemulihan sesi login.
- [ ] Bisa menghitung contoh bonus dan menjelaskan bahwa ia estimasi.
- [ ] Bisa menjelaskan mode pembayaran yang dipakai saat demo.
- [ ] Sudah mencoba ulang aplikasi dan memeriksa dokumen sesuai keadaan terbaru.
