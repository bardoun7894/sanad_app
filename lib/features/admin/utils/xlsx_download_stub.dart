import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

/// Mobile/desktop fallback: shares the `.xlsx` workbook via the system share sheet.
Future<void> saveXlsx(Uint8List bytes, String filename) async {
  final safeName = filename.endsWith('.xlsx') ? filename : '$filename.xlsx';
  final xfile = XFile.fromData(
    bytes,
    name: safeName,
    mimeType:
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  );
  await SharePlus.instance.share(
    ShareParams(files: [xfile], subject: safeName),
  );
}
