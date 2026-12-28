import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

Future<bool> bukaDialogCetak(String dokumen) async {
  final body = web.document.body;
  if (body == null) return false;

  final frame = web.HTMLIFrameElement()
    ..title = 'Struk pembayaran'
    ..tabIndex = -1
    ..setAttribute('aria-hidden', 'true')
    ..style.cssText =
        'position:fixed;width:1px;height:1px;opacity:0;pointer-events:none';

  final siap = Completer<void>();
  frame.onload = ((web.Event _) {
    if (!siap.isCompleted) siap.complete();
  }).toJS;

  try {
    frame.srcdoc = dokumen.toJS;
    body.append(frame);
    await siap.future.timeout(const Duration(seconds: 5));
    final jendela = frame.contentWindow;
    if (jendela == null) {
      frame.remove();
      return false;
    }
    final bersihkan = Timer(const Duration(minutes: 5), () => frame.remove());
    jendela.addEventListener(
      'afterprint',
      ((web.Event _) {
        bersihkan.cancel();
        frame.remove();
      }).toJS,
    );
    jendela.focus();
    jendela.print();
    return true;
  } catch (_) {
    frame.remove();
    return false;
  }
}
