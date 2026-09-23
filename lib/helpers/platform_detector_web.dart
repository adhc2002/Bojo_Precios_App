import 'dart:js' as js;

bool esIOSWebImpl() {
  try {
    final navigator = js.context['navigator'];
    final userAgent = navigator['userAgent'].toString().toLowerCase();
    return userAgent.contains('iphone') || userAgent.contains('ipad');
  } catch (_) {
    return false;
  }
}
