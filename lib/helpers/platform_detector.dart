import 'platform_detector_stub.dart'
    if (dart.library.js) 'platform_detector_web.dart';

bool esIOSWeb() => esIOSWebImpl();
