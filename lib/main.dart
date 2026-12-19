import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'art/earth.dart';
import 'services/device.dart';
import 'ui/controls.dart';
import 'ui/menu.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final device = Device(SharedPreferencesAsync());
  await Future.wait([device.load(), Earth.load()]);
  runApp(AntLife(device: device));
}

class AntLife extends StatelessWidget {
  const AntLife({required this.device, super.key});
  final Device device;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Ant Life',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      fontFamily: 'Nunito',
      scaffoldBackgroundColor: ink,
      colorScheme: ColorScheme.fromSeed(
        seedColor: mint,
        brightness: Brightness.dark,
      ),
    ),
    home: Menu(device: device),
  );
}
