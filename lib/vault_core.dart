import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

const _videoExt = ['mp4', 'mkv', 'mov', '3gp', 'webm', 'avi'];
bool isVideo(String p) => _videoExt.contains(p.split('.').last.toLowerCase());
String baseName(String p) => p.split('/').last;

class Vault {
  static late Directory root;
  static Map<String, dynamic> meta = {};

  static Future<void> init() async {
    final d = await getApplicationDocumentsDirectory();
    root = Directory('${d.path}/.vault')..createSync(recursive: true);
    for (final s in ['photo', 'video', 'backup']) {
      Directory('${root.path}/$s').createSync(recursive: true);
    }
    final f = File('${root.path}/meta.json');
    if (f.existsSync()) {
      try {
        meta = Map<String, dynamic>.from(jsonDecode(f.readAsStringSync()));
      } catch (_) {}
    }
  }

  static Directory dir(String s) => Directory('${root.path}/$s');

  static void save() =>
      File('${root.path}/meta.json').writeAsStringSync(jsonEncode(meta));

  static String rel(Directory d) => d.path.substring(root.path.length + 1);

  static Future<File> move(File f, Directory to) async {
    to.createSync(recursive: true);
    final dest = '${to.path}/${baseName(f.path)}';
    try {
      return await f.rename(dest);
    } catch (_) {
      final c = await f.copy(dest);
      await f.delete();
      return c;
    }
  }

  static int count(String kind) =>
      dir(kind).listSync(recursive: true).whereType<File>().length;
}
