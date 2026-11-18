/// Small CSV reader/writer (no dependency). Handles quoted fields, commas and
/// line breaks inside quotes, Windows line endings, an Excel BOM, and files
/// saved with `;` or tab as the separator (common in Excel outside the US).
class Csv {
  static String encode(List<List<String>> rows) {
    String esc(String s) => (s.contains(',') || s.contains('"') || s.contains('\n') || s.contains('\r'))
        ? '"${s.replaceAll('"', '""')}"'
        : s;
    return '${rows.map((r) => r.map(esc).join(',')).join('\r\n')}\r\n';
  }

  /// Picks `,` `;` or tab, whichever the header line uses most.
  static String detectDelimiter(String text) {
    final firstLine = text.split(RegExp(r'\r?\n')).firstWhere((l) => l.trim().isNotEmpty, orElse: () => '');
    var best = ',';
    var bestCount = -1;
    for (final d in [',', ';', '\t']) {
      final n = d.allMatches(firstLine).length;
      if (n > bestCount) {
        best = d;
        bestCount = n;
      }
    }
    return best;
  }

  /// Parses CSV text into rows of fields. Blank lines are skipped.
  static List<List<String>> parse(String input) {
    var text = input;
    if (text.startsWith('﻿')) text = text.substring(1); // Excel BOM
    final delim = detectDelimiter(text);
    final rows = <List<String>>[];
    var row = <String>[];
    final field = StringBuffer();
    var inQuotes = false;
    var fieldWasQuoted = false;

    void endField() {
      row.add(fieldWasQuoted ? field.toString() : field.toString().trim());
      field.clear();
      fieldWasQuoted = false;
    }

    void endRow() {
      endField();
      if (row.any((c) => c.trim().isNotEmpty)) rows.add(row);
      row = <String>[];
    }

    for (var i = 0; i < text.length; i++) {
      final ch = text[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < text.length && text[i + 1] == '"') {
            field.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          field.write(ch);
        }
      } else if (ch == '"') {
        inQuotes = true;
        fieldWasQuoted = true;
      } else if (ch == delim) {
        endField();
      } else if (ch == '\n') {
        endRow();
      } else if (ch == '\r') {
        // handled by the following \n (or a lone \r)
        if (i + 1 >= text.length || text[i + 1] != '\n') endRow();
      } else {
        field.write(ch);
      }
    }
    if (field.isNotEmpty || row.isNotEmpty || fieldWasQuoted) endRow();
    return rows;
  }

  /// Rows as maps keyed by lower-case header name. Returns (headers, records).
  static (List<String>, List<Map<String, String>>) parseWithHeader(String text) {
    final rows = parse(text);
    if (rows.isEmpty) return (<String>[], <Map<String, String>>[]);
    final headers = [for (final h in rows.first) _norm(h)];
    final records = <Map<String, String>>[
      for (final r in rows.skip(1))
        {
          for (var i = 0; i < headers.length; i++)
            if (headers[i].isNotEmpty) headers[i]: i < r.length ? r[i].trim() : '',
        }
    ];
    return (headers, records);
  }

  /// "Selling Price" / "selling-price" / " SELLING_PRICE " -> selling_price
  static String _norm(String h) =>
      h.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');
}
