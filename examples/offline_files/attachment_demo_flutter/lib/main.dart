import 'dart:async';
import 'dart:io';

import 'package:attachment_demo/src/attachment_device.dart';
import 'package:attachment_demo/src/device_panel.dart';
import 'package:attachment_demo_client/attachment_demo_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

const _server = String.fromEnvironment('SERVER_URL', defaultValue: 'http://localhost:8180/');

/// Both devices belong to it. The server believes any.
final _account = UuidValue.withValidation('0197a000-0000-7000-8000-000000000001');

void main() => runApp(const AttachmentDemo());

class const AttachmentDemo({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Offline files',
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal)),
    darkTheme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal, brightness: Brightness.dark),
    ),
    home: const _Home(),
  );
}

class const _Home() extends StatefulWidget {
  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState() extends State<_Home> {
  late final Future<List<AttachmentDevice>> _devices = _open();

  Future<List<AttachmentDevice>> _open() async {
    final directory = await getApplicationSupportDirectory();
    Future<AttachmentDevice> open(String name, {required bool downloadsAll}) => AttachmentDevice.open(
      name: name,
      account: _account,
      server: Uri.parse(_server),
      directory: Directory(path.join(directory.path, name.toLowerCase())),
      downloadsAll: downloadsAll,
    );
    return [await open('Phone', downloadsAll: true), await open('Tablet', downloadsAll: false)];
  }

  @override
  void dispose() {
    unawaited(_devices.then((devices) => Future.wait([for (final device in devices) device.close()])));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('One account, two devices')),
    body: FutureBuilder(
      future: _devices,
      builder: (context, snapshot) {
        if (snapshot.error case final error?) return Center(child: Text('The devices cannot be opened: $error'));
        final devices = snapshot.data;
        if (devices == null) return const Center(child: CircularProgressIndicator());
        return Padding(
          padding: const EdgeInsets.all(8),
          child: LayoutBuilder(
            builder: (context, constraints) => Flex(
              direction: constraints.maxWidth < 700 ? Axis.vertical : Axis.horizontal,
              children: [for (final device in devices) Expanded(child: DevicePanel(device: device))],
            ),
          ),
        );
      },
    ),
  );
}
