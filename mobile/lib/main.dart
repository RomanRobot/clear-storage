import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'di/composition_root.dart';
import 'presentation/scan_controller.dart';
import 'presentation/scan_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = await CompositionRoot.create();
  runApp(ClearStorageApp(controller: controller));
}

class ClearStorageApp extends StatelessWidget {
  final ScanController controller;

  const ClearStorageApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: controller,
      child: MaterialApp(
        title: 'Clear Storage',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
          useMaterial3: true,
        ),
        home: const ScanScreen(),
      ),
    );
  }
}
