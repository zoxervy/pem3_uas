import 'package:provider/provider.dart';

import '../../controllers/auth_controller.dart';
import '../../ui.dart';
import '../../widgets/state_views.dart';

/// Halaman 1: login. Setelah berhasil, AuthGate otomatis menampilkan
/// dashboard sesuai role.
class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  static const _akunDemo = {
    'Admin': 'admin',
    'Kasir': 'sari',
    'Waitress Rina': 'rina',
    'Waitress Budi': 'budi',
  };

  final _username = TextEditingController();
  final _password = TextEditingController();
  final _fokusPassword = FocusNode();
  bool _lihat = false;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _fokusPassword.dispose();
    super.dispose();
  }

  Future<void> _masuk() async {
    await context.read<AuthController>().login(_username.text, _password.text);
  }

  void _pilihAkun(String username) {
    if (_username.text != username) {
      _username.text = username;
      _password.clear();
      if (_lihat) setState(() => _lihat = false);
    }
    _fokusPassword.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final tema = Theme.of(context);
    return Scaffold(
      backgroundColor: tema.colorScheme.surfaceContainerLow,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: AutofillGroup(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.coffee, size: 56, color: tema.colorScheme.primary),
                    const SizedBox(height: 8),
                    Text('Aplikasi Coffee Shop',
                        style: tema.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text('Silakan login untuk melanjutkan', style: TextStyle(color: tema.hintColor)),
                    const SizedBox(height: 20),
                    ErrorBanner(auth.error),
                    TextField(
                      controller: _username,
                      enabled: !auth.loading,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.username],
                      decoration: const InputDecoration(
                          labelText: 'Username', prefixIcon: Icon(Icons.person_outline)),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _password,
                      focusNode: _fokusPassword,
                      enabled: !auth.loading,
                      obscureText: !_lihat,
                      autofillHints: const [AutofillHints.password],
                      onSubmitted: (_) => _masuk(),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          tooltip: _lihat ? 'Sembunyikan password' : 'Tampilkan password',
                          icon: Icon(_lihat ? Icons.visibility_off : Icons.visibility),
                          onPressed: () => setState(() => _lihat = !_lihat),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton(
                        onPressed: auth.loading ? null : _masuk,
                        child: auth.loading
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(strokeWidth: 2))
                            : const Text('Masuk'),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text('Pilih akun demo', style: tema.textTheme.labelLarge),
                    const SizedBox(height: 4),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      children: [
                        for (final akun in _akunDemo.entries)
                          ActionChip(
                            label: Text(akun.key),
                            onPressed: auth.loading ? null : () => _pilihAkun(akun.value),
                          ),
                      ],
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
