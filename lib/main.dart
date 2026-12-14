import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const ZKVdriveApp());
}

class ZKVdriveApp extends StatelessWidget {
  const ZKVdriveApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'ZKVdrive',
      home: Scaffold(
        body: Center(
          child: Text('ZKVdrive'),
        ),
      ),
    );
  }
}
