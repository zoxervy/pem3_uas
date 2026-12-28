import 'package:provider/provider.dart';

import '../../config/demo_login_config.dart';
import '../../controllers/auth_controller.dart';
import '../../ui.dart';
import '../../widgets/state_views.dart';

/// Halaman 1: login. Setelah berhasil, AuthGate otomatis menampilkan
/// dashboard sesuai role.
class LoginView extends StatefulWidget {
  const LoginView({
    super.key,
    @visibleForTesting this.demoPasswordAutofillEnabled,
    @visibleForTesting this.demoPasswordLookup,
  });

  /// Override khusus pengujian untuk mensimulasikan mode pengisian password demo.
  final bool? demoPasswordAutofillEnabled;

  /// Lookup password fixture khusus pengujian saat [demoPasswordAutofillEnabled] aktif.
  final String? Function(String username)? demoPasswordLookup;

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _AkunCepat {
  const _AkunCepat({
    required this.label,
    required this.username,
    required this.ikon,
  });

  final String label;
  final String username;
  final IconData ikon;
}

class _LoginViewState extends State<LoginView> {
  static const List<_AkunCepat> _akunDemo = [
    _AkunCepat(
      label: 'Admin',
      username: 'admin',
      ikon: Icons.admin_panel_settings_outlined,
    ),
    _AkunCepat(
      label: 'Kasir',
      username: 'sari',
      ikon: Icons.point_of_sale_outlined,
    ),
    _AkunCepat(
      label: 'Waitress Rina',
      username: 'rina',
      ikon: Icons.room_service_outlined,
    ),
    _AkunCepat(
      label: 'Waitress Budi',
      username: 'budi',
      ikon: Icons.room_service_outlined,
    ),
  ];

  final _username = TextEditingController();
  final _password = TextEditingController();
  final _fokusPassword = FocusNode();
  final _fokusMasuk = FocusNode();
  bool _lihat = false;
  String? _akunTerpilih;

  bool get _isiPasswordDemo =>
      widget.demoPasswordAutofillEnabled ??
      DemoLoginConfig.isPasswordAutofillEnabled();

  @override
  void initState() {
    super.initState();
    _username.addListener(_sinkronAkunTerpilih);
  }

  @override
  void dispose() {
    _username.removeListener(_sinkronAkunTerpilih);
    _username.dispose();
    _password.dispose();
    _fokusPassword.dispose();
    _fokusMasuk.dispose();
    super.dispose();
  }

  void _sinkronAkunTerpilih() {
    final teks = _username.text.trim();
    String? cocok;
    for (final akun in _akunDemo) {
      if (akun.username == teks) {
        cocok = akun.username;
        break;
      }
    }
    if (cocok != _akunTerpilih) {
      setState(() => _akunTerpilih = cocok);
    }
  }

  String? _passwordDemoUntuk(String username) {
    if (!_isiPasswordDemo) return null;
    final lookup = widget.demoPasswordLookup ?? DemoLoginConfig.demoPasswordFor;
    return lookup(username);
  }

  Future<void> _masuk() async {
    await context.read<AuthController>().login(_username.text, _password.text);
  }

  void _pilihAkun(_AkunCepat akun) {
    final gantiAkun = _username.text.trim() != akun.username;
    context.read<AuthController>().bersihkanError();

    _username.value = TextEditingValue(
      text: akun.username,
      selection: TextSelection.collapsed(offset: akun.username.length),
    );

    final passwordDemo = _passwordDemoUntuk(akun.username);
    if (passwordDemo != null) {
      _password.value = TextEditingValue(
        text: passwordDemo,
        selection: TextSelection.collapsed(offset: passwordDemo.length),
      );
      if (_lihat && gantiAkun) {
        setState(() => _lihat = false);
      }
      _fokusMasuk.requestFocus();
      return;
    }

    if (gantiAkun) {
      _password.clear();
      if (_lihat) {
        setState(() => _lihat = false);
      }
    }
    _fokusPassword.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final tema = Theme.of(context);
    final cs = tema.colorScheme;

    return Scaffold(
      backgroundColor: cs.surfaceContainerLow,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final lebar = constraints.maxWidth;
            final desktop = lebar >= 760;
            final sempit = lebar < 400;
            final paddingLuar = desktop
                ? const EdgeInsets.all(24)
                : EdgeInsets.all(sempit ? 12 : 16);
            final paddingKartu = desktop
                ? const EdgeInsets.all(28)
                : EdgeInsets.all(sempit ? 16 : 24);

            return Center(
              child: SingleChildScrollView(
                padding: paddingLuar,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: desktop ? 820 : 440),
                  child: Card(
                    color: cs.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: cs.outlineVariant),
                    ),
                    child: Padding(
                      padding: paddingKartu,
                      child: desktop
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 11,
                                  child: _bangunBagianForm(
                                    tema: tema,
                                    auth: auth,
                                    sempit: false,
                                  ),
                                ),
                                const SizedBox(width: 24),
                                Expanded(
                                  flex: 9,
                                  child: _bangunBagianLoginCepat(
                                    tema: tema,
                                    loading: auth.loading,
                                    satuKolom: true,
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _bangunBagianForm(
                                  tema: tema,
                                  auth: auth,
                                  sempit: sempit,
                                ),
                                const SizedBox(height: 16),
                                _bangunBagianLoginCepat(
                                  tema: tema,
                                  loading: auth.loading,
                                  satuKolom: false,
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _bangunBagianForm({
    required ThemeData tema,
    required AuthController auth,
    required bool sempit,
  }) {
    final cs = tema.colorScheme;
    return AutofillGroup(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: sempit ? 44 : 48,
                height: sempit ? 44 : 48,
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.coffee,
                  size: sempit ? 24 : 28,
                  color: cs.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        'Aplikasi Coffee Shop',
                        style: (sempit
                                ? tema.textTheme.titleLarge
                                : tema.textTheme.headlineSmall)
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Masuk dengan akun staf untuk melanjutkan',
                      style: tema.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          ErrorBanner(auth.error),
          TextField(
            controller: _username,
            enabled: !auth.loading,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.username],
            decoration: const InputDecoration(
              labelText: 'Username',
              prefixIcon: Icon(Icons.person_outline),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            focusNode: _fokusPassword,
            enabled: !auth.loading,
            obscureText: !_lihat,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            onSubmitted: (_) => _masuk(),
            decoration: InputDecoration(
              labelText: 'Password',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                tooltip: _lihat ? 'Sembunyikan password' : 'Tampilkan password',
                icon: Icon(_lihat ? Icons.visibility_off : Icons.visibility),
                onPressed: auth.loading
                    ? null
                    : () => setState(() => _lihat = !_lihat),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton(
              focusNode: _fokusMasuk,
              onPressed: auth.loading ? null : _masuk,
              child: auth.loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Masuk'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bangunBagianLoginCepat({
    required ThemeData tema,
    required bool loading,
    required bool satuKolom,
  }) {
    final cs = tema.colorScheme;
    final isiPassword = _isiPasswordDemo;
    final labelMode = isiPassword ? 'Demo lokal' : 'Username saja';
    final keteranganMode = isiPassword
        ? 'Mode demo lokal aktif: mengetuk akun mengisi username dan password demo. Tekan Masuk untuk login.'
        : 'Ketuk akun untuk mengisi username, lalu masukkan password secara manual.';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.bolt_outlined, size: 18, color: cs.primary),
                  const SizedBox(width: 6),
                  Semantics(
                    header: true,
                    child: Text(
                      'Login Cepat',
                      style: tema.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isiPassword
                      ? cs.tertiaryContainer
                      : cs.secondaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  labelMode,
                  style: tema.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: isiPassword
                        ? cs.onTertiaryContainer
                        : cs.onSecondaryContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            keteranganMode,
            style: tema.textTheme.bodySmall?.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, box) {
              final pakaiDuaKolom = !satuKolom && box.maxWidth >= 260;
              if (!pakaiDuaKolom) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < _akunDemo.length; i++) ...[
                      if (i > 0) const SizedBox(height: 8),
                      _TombolAkunCepat(
                        key: Key('quick-login-${_akunDemo[i].username}'),
                        akun: _akunDemo[i],
                        terpilih: _akunTerpilih == _akunDemo[i].username,
                        isiPasswordDemo: isiPassword,
                        onPressed:
                            loading ? null : () => _pilihAkun(_akunDemo[i]),
                      ),
                    ],
                  ],
                );
              }

              const jarak = 8.0;
              final lebarItem = (box.maxWidth - jarak) / 2;
              return Wrap(
                spacing: jarak,
                runSpacing: jarak,
                children: [
                  for (final akun in _akunDemo)
                    SizedBox(
                      width: lebarItem,
                      child: _TombolAkunCepat(
                        key: Key('quick-login-${akun.username}'),
                        akun: akun,
                        terpilih: _akunTerpilih == akun.username,
                        isiPasswordDemo: isiPassword,
                        onPressed: loading ? null : () => _pilihAkun(akun),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _TombolAkunCepat extends StatelessWidget {
  const _TombolAkunCepat({
    super.key,
    required this.akun,
    required this.terpilih,
    required this.isiPasswordDemo,
    required this.onPressed,
  });

  final _AkunCepat akun;
  final bool terpilih;
  final bool isiPasswordDemo;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final aktif = onPressed != null;
    final latar = terpilih ? cs.primaryContainer : cs.surface;
    final warnaTeks = terpilih ? cs.onPrimaryContainer : cs.onSurface;
    final warnaSub = terpilih ? cs.onPrimaryContainer : cs.onSurfaceVariant;
    final warnaGaris = terpilih ? cs.primary : cs.outlineVariant;

    return Semantics(
      button: true,
      selected: terpilih,
      enabled: aktif,
      hint: isiPasswordDemo
          ? 'Isi username dan password demo'
          : 'Isi username saja',
      child: Opacity(
        opacity: aktif ? 1 : 0.6,
        child: Material(
          color: latar,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: warnaGaris, width: terpilih ? 1.5 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Row(
                  children: [
                    Icon(
                      akun.ikon,
                      size: 18,
                      color: terpilih ? cs.primary : cs.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            akun.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tema.textTheme.labelLarge?.copyWith(
                              color: warnaTeks,
                              fontWeight:
                                  terpilih ? FontWeight.w700 : FontWeight.w600,
                            ),
                          ),
                          Text(
                            '@${akun.username}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tema.textTheme.bodySmall?.copyWith(
                              color: warnaSub,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (terpilih) ...[
                      const SizedBox(width: 4),
                      Icon(
                        Icons.check_circle,
                        size: 16,
                        color: cs.primary,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
