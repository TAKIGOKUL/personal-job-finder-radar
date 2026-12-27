import 'package:pdfrx/pdfrx.dart';

/// All text in a PDF on this device.
Future<String> pdfText(String path) async {
  await pdfrxFlutterInitialize();
  final doc = await PdfDocument.openFile(path);
  try {
    final out = StringBuffer();
    for (final p in doc.pages) {
      out.writeln((await p.loadText())?.fullText ?? '');
    }
    return '$out';
  } finally {
    await doc.dispose();
  }
}
