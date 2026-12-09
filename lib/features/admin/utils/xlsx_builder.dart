import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// A single worksheet inside an `.xlsx` workbook.
class XlsxSheet {
  final String name;
  final List<List<Object?>> rows;
  final bool rightToLeft;

  const XlsxSheet({
    required this.name,
    required this.rows,
    this.rightToLeft = false,
  });
}

/// Pure-Dart OOXML `.xlsx` workbook builder supporting multiple worksheets,
/// UTF-8 Arabic & English strings, numeric cells, bold styled header row,
/// RTL sheet views, and auto-sized column widths.
class XlsxBuilder {
  XlsxBuilder._();

  /// Encodes one or more [XlsxSheet]s into valid `.xlsx` (ZIP) bytes.
  static Uint8List buildWorkbook(List<XlsxSheet> sheets) {
    final safeSheets = sheets.isEmpty
        ? [
            const XlsxSheet(name: 'Sheet1', rows: []),
          ]
        : _deduplicateSheetNames(sheets);

    final archive = Archive();

    void addXml(String path, String xml) {
      final bytes = utf8.encode(xml);
      archive.addFile(ArchiveFile(path, bytes.length, bytes));
    }

    addXml('[Content_Types].xml', _contentTypesXml(safeSheets.length));
    addXml('_rels/.rels', _rootRelsXml());
    addXml('xl/workbook.xml', _workbookXml(safeSheets));
    addXml('xl/_rels/workbook.xml.rels', _workbookRelsXml(safeSheets.length));
    addXml('xl/styles.xml', _stylesXml());

    for (var i = 0; i < safeSheets.length; i++) {
      addXml('xl/worksheets/sheet${i + 1}.xml', _worksheetXml(safeSheets[i]));
    }

    final encoded = ZipEncoder().encode(archive);
    return Uint8List.fromList(encoded);
  }

  /// Sanitizes an Excel worksheet name (max 31 chars, no []:*?/\ chars).
  static String sanitizeSheetName(String raw, {int fallbackIndex = 1}) {
    var cleaned = raw
        .replaceAll(RegExp(r'[\[\]:*?/\\]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.startsWith("'")) cleaned = cleaned.substring(1).trim();
    if (cleaned.endsWith("'")) {
      cleaned = cleaned.substring(0, cleaned.length - 1).trim();
    }
    if (cleaned.isEmpty) cleaned = 'Sheet$fallbackIndex';
    if (cleaned.length > 31) cleaned = cleaned.substring(0, 31).trim();
    return cleaned;
  }

  static List<XlsxSheet> _deduplicateSheetNames(List<XlsxSheet> sheets) {
    final used = <String>{};
    final result = <XlsxSheet>[];
    for (var i = 0; i < sheets.length; i++) {
      final base = sanitizeSheetName(sheets[i].name, fallbackIndex: i + 1);
      var candidate = base;
      var suffix = 2;
      while (used.contains(candidate.toLowerCase())) {
        final tag = ' $suffix';
        final maxBase = 31 - tag.length;
        final trimmed =
            base.length > maxBase ? base.substring(0, maxBase).trim() : base;
        candidate = '$trimmed$tag';
        suffix++;
      }
      used.add(candidate.toLowerCase());
      result.add(
        XlsxSheet(
          name: candidate,
          rows: sheets[i].rows,
          rightToLeft: sheets[i].rightToLeft,
        ),
      );
    }
    return result;
  }

  static String _escapeXml(String value) {
    // Strip illegal XML 1.0 control characters (except tab, LF, CR).
    final stripped = value.replaceAll(
      RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'),
      '',
    );
    return stripped
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  static String _colLetter(int indexZeroBased) {
    var n = indexZeroBased + 1;
    final buffer = StringBuffer();
    while (n > 0) {
      final rem = (n - 1) % 26;
      buffer.writeCharCode(65 + rem);
      n = (n - 1) ~/ 26;
    }
    return buffer.toString().split('').reversed.join();
  }

  static String _contentTypesXml(int sheetCount) {
    final sheetOverrides = StringBuffer();
    for (var i = 1; i <= sheetCount; i++) {
      sheetOverrides.writeln(
        '  <Override PartName="/xl/worksheets/sheet$i.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>',
      );
    }
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">\n'
        '  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>\n'
        '  <Default Extension="xml" ContentType="application/xml"/>\n'
        '  <Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>\n'
        '  <Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>\n'
        '$sheetOverrides'
        '</Types>';
  }

  static String _rootRelsXml() =>
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">\n'
      '  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>\n'
      '</Relationships>';

  static String _workbookXml(List<XlsxSheet> sheets) {
    final sheetTags = StringBuffer();
    for (var i = 0; i < sheets.length; i++) {
      final idx = i + 1;
      sheetTags.writeln(
        '    <sheet name="${_escapeXml(sheets[i].name)}" sheetId="$idx" r:id="rId$idx"/>',
      );
    }
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
        '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">\n'
        '  <sheets>\n'
        '$sheetTags'
        '  </sheets>\n'
        '</workbook>';
  }

  static String _workbookRelsXml(int sheetCount) {
    final rels = StringBuffer();
    for (var i = 1; i <= sheetCount; i++) {
      rels.writeln(
        '  <Relationship Id="rId$i" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet$i.xml"/>',
      );
    }
    final styleId = sheetCount + 1;
    rels.writeln(
      '  <Relationship Id="rId$styleId" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>',
    );
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">\n'
        '$rels'
        '</Relationships>';
  }

  /// Style 0 = regular body cell (wrap text enabled).
  /// Style 1 = bold header row with soft Sanad blue fill.
  static String _stylesXml() =>
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">\n'
      '  <fonts count="2">\n'
      '    <font><sz val="11"/><name val="Calibri"/></font>\n'
      '    <font><b/><sz val="11"/><color rgb="FF102A43"/><name val="Calibri"/></font>\n'
      '  </fonts>\n'
      '  <fills count="3">\n'
      '    <fill><patternFill patternType="none"/></fill>\n'
      '    <fill><patternFill patternType="gray125"/></fill>\n'
      '    <fill><patternFill patternType="solid"><fgColor rgb="FFEAF3FA"/><bgColor indexed="64"/></patternFill></fill>\n'
      '  </fills>\n'
      '  <borders count="2">\n'
      '    <border><left/><right/><top/><bottom/><diagonal/></border>\n'
      '    <border>\n'
      '      <left style="thin"><color rgb="FFD5E2EE"/></left>\n'
      '      <right style="thin"><color rgb="FFD5E2EE"/></right>\n'
      '      <top style="thin"><color rgb="FFD5E2EE"/></top>\n'
      '      <bottom style="thin"><color rgb="FFB0C9DE"/></bottom>\n'
      '      <diagonal/>\n'
      '    </border>\n'
      '  </borders>\n'
      '  <cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>\n'
      '  <cellXfs count="2">\n'
      '    <xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0" applyAlignment="1"><alignment vertical="center" wrapText="1"/></xf>\n'
      '    <xf numFmtId="0" fontId="1" fillId="2" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment vertical="center" wrapText="1"/></xf>\n'
      '  </cellXfs>\n'
      '</styleSheet>';

  static String _worksheetXml(XlsxSheet sheet) {
    final maxCols = sheet.rows.fold<int>(
      0,
      (prev, row) => row.length > prev ? row.length : prev,
    );
    final colWidths = List<int>.filled(maxCols, 12);

    for (final row in sheet.rows) {
      for (var c = 0; c < row.length; c++) {
        final raw = row[c]?.toString() ?? '';
        final firstLine = raw.split('\n').fold<int>(
          0,
          (m, line) => line.length > m ? line.length : m,
        );
        final candidate = (firstLine + 4).clamp(12, 56);
        if (candidate > colWidths[c]) colWidths[c] = candidate;
      }
    }

    final colsXml = StringBuffer();
    if (maxCols > 0) {
      colsXml.writeln('  <cols>');
      for (var c = 0; c < maxCols; c++) {
        final colNum = c + 1;
        colsXml.writeln(
          '    <col min="$colNum" max="$colNum" width="${colWidths[c]}" customWidth="1"/>',
        );
      }
      colsXml.writeln('  </cols>');
    }

    final rowsXml = StringBuffer();
    for (var r = 0; r < sheet.rows.length; r++) {
      final rowNum = r + 1;
      final isHeader = r == 0;
      final styleAttr = isHeader ? ' s="1"' : ' s="0"';
      final rowHeightAttr = isHeader ? ' ht="24" customHeight="1"' : '';
      rowsXml.writeln('    <row r="$rowNum"$rowHeightAttr>');
      final row = sheet.rows[r];
      for (var c = 0; c < row.length; c++) {
        final ref = '${_colLetter(c)}$rowNum';
        final val = row[c];
        if (val == null) {
          rowsXml.writeln('      <c r="$ref"$styleAttr/>');
        } else if (val is num && val.isFinite) {
          rowsXml.writeln('      <c r="$ref"$styleAttr><v>$val</v></c>');
        } else {
          final text = _escapeXml(val.toString());
          rowsXml.writeln(
            '      <c r="$ref" t="inlineStr"$styleAttr><is><t xml:space="preserve">$text</t></is></c>',
          );
        }
      }
      rowsXml.writeln('    </row>');
    }

    final rtlAttr = sheet.rightToLeft ? ' rightToLeft="1"' : '';
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
        '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">\n'
        '  <sheetViews><sheetView workbookViewId="0"$rtlAttr/></sheetViews>\n'
        '$colsXml'
        '  <sheetData>\n'
        '$rowsXml'
        '  </sheetData>\n'
        '</worksheet>';
  }
}
