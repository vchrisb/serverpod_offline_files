import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

/// An image of its own each time, to add without having to look for one.
Future<Uint8List> sampleImage([Random? random]) async {
  random ??= Random();
  const size = Size(800, 600);
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  Color color(double opacity) =>
      Color.fromRGBO(random!.nextInt(256), random.nextInt(256), random.nextInt(256), opacity);
  canvas.drawRect(Offset.zero & size, Paint()..color = color(1));
  for (var i = 0; i < 12; i++) {
    canvas.drawCircle(
      Offset(random.nextDouble() * size.width, random.nextDouble() * size.height),
      40 + random.nextDouble() * 160,
      Paint()..color = color(0.6),
    );
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.toInt(), size.height.toInt());
  picture.dispose();
  try {
    final png = await image.toByteData(format: ImageByteFormat.png);
    return Uint8List.sublistView(png!);
  } finally {
    image.dispose();
  }
}
