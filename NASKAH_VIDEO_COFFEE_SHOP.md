# Naskah 12 video belajar kode Coffee Shop

## 1. Model, View, dan Controller

Saat pelanggan menekan tombol tambah kopi, bagian kode mana yang bekerja? Di aplikasi ini, Model, View, dan Controller punya tugas berbeda. Model Menu menyimpan informasi seperti nama, harga, dan ketersediaan kopi. Menu Pelanggan View memakai informasi itu untuk menampilkan kartu menu dan tombol tambah. Saat tombol ditekan, layar meneruskan pilihan ke Pelanggan Controller. Controller menambahkan kopi ke keranjang atau menaikkan jumlah kalau kopi itu sudah dipilih. Setelah datanya berubah, layar memperbarui angka yang terlihat. Jadi, untuk mencari asal harga, buka model. Untuk mencari tampilan tombol, buka view. Untuk mengikuti tindakan setelah tombol ditekan, buka controller.

## 2. Class, objek, dan properti

Di kode, nama Menu bisa muncul berkali-kali. Apa bedanya class Menu dengan satu menu kopi? Class mendefinisikan bentuk data yang bisa dimiliki setiap objek Menu. Misalnya, ada properti namaMenu untuk nama produk dan harga untuk nominalnya. Satu objek bisa menyimpan Es Kopi Susu seharga delapan belas ribu rupiah. Objek lain bisa menyimpan Americano dengan harga berbeda. Keduanya dibuat memakai class yang sama. Saat kode menulis menu titik harga, yang dibaca adalah harga dari objek yang sedang dipegang. Pada class ini, harga bertanda final, sehingga nilainya ditetapkan saat objek dibuat.

## 3. Constructor

Constructor menentukan data awal saat sebuah objek dibuat. Coba lihat pemanggilan Menu dengan namaMenu dan harga di dalam kurung. Nama yang ditulis sebelum titik dua menunjukkan parameter yang sedang diisi. Karena argumennya bernama, kamu bisa menulis harga dulu atau nama menu dulu. Di definisi constructor, tulisan this titik harga memasukkan nilai argumen langsung ke properti harga. Kata required membuat argumen itu wajib diberikan. Di Menu, ID, kategori, nama, dan harga semuanya wajib. Properti tersedia punya nilai bawaan true. Jadi kalau pemanggil melewatkan argumen tersedia, objek yang dibuat langsung dianggap tersedia.

## 4. Method, getter, dan return

Saat keranjang berubah, ada kode yang mengubah isi dan ada kode yang menghitung hasilnya. Tambah Ke Keranjang adalah method yang menerima satu objek Menu. Kalau kopi itu sudah ada, method ini menaikkan jumlahnya. Kalau belum, method ini membuat baris baru. Method tersebut bertipe void, karena hasil yang diperlukan adalah perubahan pada keranjang. Total Keranjang adalah getter. Kamu membacanya seperti properti, tanpa tanda kurung. Saat dibaca, getter menjumlahkan subtotal seluruh baris. Dua kopi seharga delapan belas ribu menghasilkan total tiga puluh enam ribu. Nilai itulah yang dikembalikan ke bagian layar yang membacanya.

## 5. Extends, super, dan override

Kenapa Pelanggan Controller bisa memakai method jalankan yang ditulis di file lain? Kata extends membuat controller itu mewarisi bagian yang tersedia dari Base Controller. Di sana sudah ada logika untuk menandai loading dan menyimpan pesan kesalahan. Pada constructor, super titik api meneruskan objek layanan API ke constructor induknya. Dengan begitu, Base Controller bisa menyimpan layanan yang akan dipakai oleh controller pelanggan. Kata override juga muncul di kode Flutter. Pada method build, tanda itu menunjukkan bahwa class memberi implementasinya sendiri untuk method yang sudah dikenal Flutter. Di situ layar menentukan widget mana yang harus ditampilkan.

## 6. With dan mixin

Pelanggan memakai keranjang saat memesan. Waitress juga memakai keranjang saat mengubah isi pesanan. Operasi tambah, kurang, dan hitung total dibutuhkan di kedua tempat. Di proyek ini, semua operasi itu dikumpulkan dalam Keranjang Mixin. Kata with memasangnya pada Pelanggan Controller dan Pesanan Controller. Setelah dipasang, keduanya bisa memakai method yang sama. Masing-masing controller tetap memiliki daftar keranjangnya sendiri. Jadi saat pelanggan menambah satu kopi, keranjang untuk pengeditan pesanan waitress tidak ikut bertambah. Di sini, extends memberi controller kemampuan dasar seperti loading. With menambahkan kemampuan mengelola keranjang pada controller yang membutuhkannya.

## 7. Tipe data dan null

Saat membaca kode Dart, lihat dulu tipe yang tertulis di samping nama variabel. Int berarti bilangan bulat, seperti harga kopi dalam rupiah. String berarti teks, seperti nama menu. List dengan tipe Menu berarti daftar yang berisi objek Menu. Map dengan kunci String memungkinkan kode mencari nilai lewat nama seperti harga atau deskripsi. Tanda tanya setelah String berarti nilainya boleh null. Di model Menu, deskripsi memang boleh kosong. Kalau kamu membaca deskripsi lalu memakai operator dua tanda tanya, Dart mengambil nilai cadangan saat deskripsinya null. Misalnya, layar bisa menampilkan tulisan Deskripsi belum tersedia.

## 8. Widget, State, dan siklus hidup

Layar status pesanan perlu meminta kabar terbaru selama pelanggan masih membukanya. Status Pesanan View adalah widget yang dibuat dengan token pelacakan. Objek State menangani kapan pembaruan dimulai dan bagaimana layar dibangun. Saat State pertama kali dipasang, Flutter memanggil init State. Kode menjadwalkan permintaan status pertama, lalu memasang timer setiap empat detik. Method build membaca status terbaru untuk menyusun tampilan. Flutter bisa memanggil build berkali-kali ketika data berubah. Timer berhenti saat pesanan disajikan atau dibatalkan. Saat State dilepas permanen, method dispose pada Polling Mixin juga membatalkan timer agar tidak terus meminta status.

## 9. Provider dan notifyListeners

Kenapa angka pada keranjang langsung berubah setelah tombol tambah ditekan? Layar mengambil Pelanggan Controller lewat Provider. Di bagian build, context titik watch membuat layar berlangganan pada perubahan controller. Saat kamu menambah kopi, method tambah Ke Keranjang menaikkan jumlahnya dan memanggil notify Listeners. Widget yang berlangganan kemudian bisa dibangun ulang dan membaca jumlah terbaru. Ada juga context titik read. Kode memakainya saat tombol Kirim hanya perlu mengambil controller untuk menjalankan satu aksi. Read mengambil controller saat itu. Watch membuat tampilan terus mengikuti perubahan data. Itu sebabnya angka keranjang tetap sesuai dengan isinya.

## 10. Future, async, dan await

Mengambil menu dari server membutuhkan waktu. Di Dart, Future mewakili hasil dari pekerjaan yang belum selesai. Pada method muat Menu, fungsi async memanggil layanan API untuk meminta daftar menu. Kata await menunda kelanjutan fungsi itu sampai respons tiba. Selama menunggu, Flutter masih bisa menggambar layar dan menampilkan indikator loading. Base Controller menyalakan loading sebelum menjalankan aksi. Saat data datang, controller mengisinya ke daftar menu. Kalau permintaan gagal, Base Controller menyimpan pesan kesalahan. Pada akhir proses, loading dimatikan dalam kedua keadaan. Dari perubahan itu, layar tahu kapan harus menampilkan menu atau pesan gagal.

## 11. JSON dan fromJson

Saat server mengirim daftar menu, responsnya berisi JSON. Di situ nama produk bisa muncul dengan kunci nama garis bawah menu. Setelah respons dibaca, Dart punya data berupa pasangan nama dan nilai. Constructor bernama Menu from Json mengambil nilai dari pasangan itu. Kunci nama garis bawah menu masuk ke properti Dart bernama namaMenu. Nilai harga dibaca lewat fungsi bantu to Int supaya cocok dengan tipe bilangan bulat di model. Pelanggan Controller melakukan proses ini untuk setiap baris menu. Hasilnya berupa daftar objek Menu. Layar tinggal membaca properti seperti namaMenu dan harga saat menyusun kartu.

## 12. Bedah satu klik Kirim Pesanan

Saat pelanggan menekan Kirim, layar memanggil method kirim di Pelanggan Controller. Method itu memeriksa keranjang dan menyiapkan daftar yang berisi ID menu, jumlah, serta catatan. Layanan API mengirim daftar itu bersama kode meja pada alamat permintaan. Di PHP, router memilih handler publik Pesan. Handler mengambil harga dari database, menghitung total, lalu menyimpan pesanan dan rincian item dalam satu transaksi. Responsnya membawa pesanan serta token pelacakan. Dart membacanya sebagai objek Pesanan dan controller mengosongkan keranjang. Layar memakai token tadi untuk membuka halaman status. Dari sana, pelanggan bisa mengikuti pesanan yang baru saja dikirim.
