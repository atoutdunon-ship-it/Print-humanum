import 'dart:io';
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Bibliothèque locale des documents produits (scans, conversions, modèles).
class DocLibrary {
  DocLibrary._();
  static final instance = DocLibrary._();

  Directory? _dir;

  Future<Directory> dir() async {
    if (_dir != null) return _dir!;
    final base = await getApplicationDocumentsDirectory();
    _dir = Directory(p.join(base.path, 'Print Humanum'));
    if (!await _dir!.exists()) await _dir!.create(recursive: true);
    return _dir!;
  }

  static const supported = {'.pdf', '.jpg', '.jpeg', '.png', '.webp', '.txt', '.docx'};

  Future<List<File>> list() async {
    final d = await dir();
    final files = d
        .listSync()
        .whereType<File>()
        .where((f) => supported.contains(p.extension(f.path).toLowerCase()))
        .toList()
      ..sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    return files;
  }

  /// Nom de fichier sans « _ » : mots séparés par des espaces.
  String stamp(String prefix) => '$prefix ${DateFormat('yyyy-MM-dd HH.mm.ss').format(DateTime.now())}';

  Future<File> save(String baseName, String ext, Uint8List bytes) async {
    final d = await dir();
    var path = p.join(d.path, '$baseName.$ext');
    var i = 2;
    while (await File(path).exists()) {
      path = p.join(d.path, '$baseName ($i).$ext');
      i++;
    }
    return File(path).writeAsBytes(bytes, flush: true);
  }

  Future<File> rename(File f, String newBase) async {
    final target = p.join(p.dirname(f.path), '$newBase${p.extension(f.path)}');
    return f.rename(target);
  }
}

enum DocKind { pdf, image, text, word, other }

DocKind kindOf(String path) {
  switch (p.extension(path).toLowerCase()) {
    case '.pdf':
      return DocKind.pdf;
    case '.jpg':
    case '.jpeg':
    case '.png':
    case '.webp':
      return DocKind.image;
    case '.txt':
      return DocKind.text;
    case '.docx':
      return DocKind.word;
    default:
      return DocKind.other;
  }
}
