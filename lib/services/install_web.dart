import 'dart:js_interop';

@JS('antLifeInstalled')
external bool _installed();

@JS('antLifeInstall')
external JSPromise<JSBoolean> _install();

bool get showInstall => !_installed();
Future<bool> requestInstall() async => (await _install().toDart).toDart;
