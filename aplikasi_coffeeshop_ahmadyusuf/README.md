# aplikasi_coffeeshop_ahmadyusuf

Flutter web (MVC + provider) untuk pelanggan, waitress, kasir, dan admin.

```
flutter pub get
flutter test
flutter run -d chrome --web-port 8080      # memakai API Laragon: http://localhost/resto-api/api
```

Alamat API diatur di `lib/config/api_config.dart`:
- `flutter run` (debug): `http://localhost/resto-api/api` (backend di `C:\laragon\www\resto-api`, lihat `../backend/README.md`);
- build rilis web: `/api` di domain yang sama (server);
- alamat lain: `--dart-define=API_BASE=http://alamat/api`.

Login Cepat di halaman login (`lib/config/demo_login_config.dart`):
- build biasa / rilis: hanya mengisi username (password tetap diketik manual);
- pengisian otomatis password seed khusus demo lokal (non-rilis, dan pada web hanya untuk `localhost`/loopback):
  `flutter run -d chrome --web-port 8080 --dart-define=DEMO_AUTOFILL_PASSWORD=true`.
