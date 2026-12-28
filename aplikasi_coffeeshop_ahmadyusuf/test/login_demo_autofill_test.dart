import 'dart:convert';

import 'package:aplikasi_coffeeshop_ahmadyusuf/config/demo_login_config.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/controllers/auth_controller.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/services/api_service.dart';
import 'package:aplikasi_coffeeshop_ahmadyusuf/views/auth/login_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('perilaku compile-time Login Cepat sesuai flag DEMO_AUTOFILL_PASSWORD', (tester) async {
    var loginCalls = 0;
    Map<String, dynamic>? lastPayload;
    final api = ApiService(
      baseUrl: 'http://test/api',
      client: MockClient((req) async {
        if (req.url.path.endsWith('/login')) {
          loginCalls++;
          lastPayload = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
          return _json({
            'token': 't-demo',
            'user': {
              'id': 4,
              'nama': 'Sari',
              'username': lastPayload!['username'],
              'role': 'kasir',
              'aktif': true,
            },
          });
        }
        return _json({'message': 'not found'}, 404);
      }),
    );

    final auth = AuthController(api);
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthController>.value(
        value: auth,
        child: const MaterialApp(home: LoginView()),
      ),
    );
    await tester.pumpAndSettle();

    final usernameField = find.byType(TextField).first;
    final passwordField = find.byType(TextField).last;

    if (!DemoLoginConfig.compileTimeEnabled) {
      expect(DemoLoginConfig.isPasswordAutofillEnabled(), isFalse);
      expect(DemoLoginConfig.demoPasswordFor('admin'), isNull);
      expect(DemoLoginConfig.demoPasswordFor('sari'), isNull);
      expect(DemoLoginConfig.demoPasswordFor('rina'), isNull);
      expect(DemoLoginConfig.demoPasswordFor('budi'), isNull);

      expect(find.text('Username saja'), findsOneWidget);
      await tester.tap(find.byKey(const Key('quick-login-sari')));
      await tester.pumpAndSettle();

      expect(tester.widget<TextField>(usernameField).controller!.text, 'sari');
      expect(tester.widget<TextField>(passwordField).controller!.text, isEmpty);
      expect(tester.widget<TextField>(passwordField).focusNode!.hasFocus, isTrue);
      expect(loginCalls, 0);
      return;
    }

    // Mode demo lokal aktif lewat --dart-define=DEMO_AUTOFILL_PASSWORD=true
    expect(DemoLoginConfig.isPasswordAutofillEnabled(), isTrue);
    expect(DemoLoginConfig.demoPasswordFor('admin'), 'admin123');
    expect(DemoLoginConfig.demoPasswordFor('sari'), 'kasir123');
    expect(DemoLoginConfig.demoPasswordFor('rina'), 'waitress123');
    expect(DemoLoginConfig.demoPasswordFor('budi'), 'waitress123');
    expect(DemoLoginConfig.demoPasswordFor('asing'), isNull);

    expect(find.text('Demo lokal'), findsOneWidget);
    expect(
      find.textContaining('mengisi username dan password demo'),
      findsOneWidget,
    );

    const akunSeed = [
      ('admin', 'admin123'),
      ('rina', 'waitress123'),
      ('budi', 'waitress123'),
      ('sari', 'kasir123'),
    ];
    for (final (username, password) in akunSeed) {
      await tester.tap(find.byKey(Key('quick-login-$username')));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(usernameField).controller!.text, username);
      expect(tester.widget<TextField>(passwordField).controller!.text, password);
      expect(loginCalls, 0); // tidak pernah login otomatis
    }

    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(loginCalls, 1);
    expect(lastPayload, {'username': 'sari', 'password': 'kasir123'});
    expect(auth.sudahLogin, isTrue);
  });
}
