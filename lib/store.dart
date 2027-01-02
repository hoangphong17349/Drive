import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';

const folderChannel = MethodChannel('folder');
const docExtension = '.sdoc';

/// File ghi màu thư mục, nằm ngoài cùng và không hiện trong danh sách.
const colorsFile = 'mau-thu-muc.json';

/// Một file hoặc thư mục trong thư mục đã chọn.
class Item {
  Item(this.path, {required this.isDir, this.size = 0});

  factory Item.fromMap(Map<dynamic, dynamic> map) => Item(
        map['name'] as String,
        isDir: map['dir'] == true,
        size: map['size'] as int,
      );

  /// Đường dẫn tính từ thư mục đã chọn.
  final String path;
  final bool isDir;
  final int size;

  String get name => path.substring(path.lastIndexOf('/') + 1);
  bool get isDoc => !isDir && name.endsWith(docExtension);

  /// Tên hiện trên màn hình: tài liệu thì ẩn đuôi.
  String get label =>
      isDoc ? name.substring(0, name.length - docExtension.length) : name;
}

String joinPath(String dir, String name) => dir.isEmpty ? name : '$dir/$name';

/// Thư mục xếp trước, sau đó theo tên. Có [query] thì tìm cả thư mục con.
Future<List<Item>> listItems(String dir, {String query = ''}) async {
  final q = query.trim().toLowerCase();
  final raw = (await folderChannel.invokeListMethod<Map<dynamic, dynamic>>(
      'list', {'dir': dir, 'recursive': q.isNotEmpty}))!;
  return raw
      .map(Item.fromMap)
      .where((i) =>
          i.path != colorsFile && i.label.toLowerCase().contains(q))
      .toList()
    ..sort((a, b) {
      if (a.isDir != b.isDir) return a.isDir ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
}

String parentOf(String path) =>
    path.contains('/') ? path.substring(0, path.lastIndexOf('/')) : '';

/// Bỏ những mục đã nằm trong một thư mục cũng được chọn.
List<Item> topLevel(List<Item> items) => items
    .where((i) => !items.any((d) => d.isDir && i.path.startsWith('${d.path}/')))
    .toList();

/// Các thư mục có thể chuyển [items] tới, "" là ngoài cùng.
Future<List<String>> moveTargets(List<Item> items) async {
  final all = await folderChannel.invokeListMethod<Map<dynamic, dynamic>>(
      'list', {'dir': '', 'recursive': true});
  return [
    '',
    ...all!.map(Item.fromMap).where((i) => i.isDir).map((i) => i.path),
  ]
      // Bỏ nơi tất cả đang nằm, các thư mục đang chọn và thư mục con của chúng.
      .where((d) =>
          !items.every((i) => parentOf(i.path) == d) &&
          !items.any(
              (i) => i.isDir && (d == i.path || d.startsWith('${i.path}/'))))
      .toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
}

/// Màu đã đặt: đường dẫn thư mục -> tên màu.
Future<Map<String, String>> readColors() async {
  final root = await folderChannel.invokeListMethod<Map<dynamic, dynamic>>(
      'list', {'dir': '', 'recursive': false});
  if (!root!.any((e) => e['name'] == colorsFile)) return {};
  final text =
      await folderChannel.invokeMethod<String>('read', {'name': colorsFile});
  try {
    return Map<String, String>.from(jsonDecode(text!) as Map);
  } catch (_) {
    return {}; // file hỏng thì coi như chưa đặt màu
  }
}

Future<void> _writeColors(Map<String, String> colors) => folderChannel
    .invokeMethod('write', {'name': colorsFile, 'text': jsonEncode(colors)});

/// Đặt màu cho các thư mục, [color] null là về màu mặc định.
Future<void> setColors(Iterable<String> paths, String? color) async {
  final colors = await readColors();
  for (final path in paths) {
    if (color == null) {
      colors.remove(path);
    } else {
      colors[path] = color;
    }
  }
  await _writeColors(colors);
}

/// Giữ màu đi theo thư mục khi đổi tên, di chuyển ([to] mới) hoặc xóa (null),
/// kể cả các thư mục con.
Future<void> moveColors(String from, String? to) async {
  final colors = await readColors();
  final hits =
      colors.keys.where((k) => k == from || k.startsWith('$from/')).toList();
  if (hits.isEmpty) return;
  for (final key in hits) {
    final color = colors.remove(key)!;
    if (to != null) colors['$to${key.substring(from.length)}'] = color;
  }
  await _writeColors(colors);
}

/// Trả về lỗi nếu tên không dùng được, ngược lại trả về null.
String? checkName(String name) {
  final n = name.trim();
  if (n.isEmpty) return 'Tên không được để trống';
  if (n.startsWith('.') || RegExp(r'[/\\:*?"<>|]').hasMatch(n)) {
    return 'Tên không hợp lệ';
  }
  return null;
}

/// Mã định danh của tài liệu: 10 ký tự ngẫu nhiên, giữ nguyên khi đổi tên hay chuyển chỗ.
String newId() {
  const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
  final random = Random.secure();
  return [for (var i = 0; i < 10; i++) chars[random.nextInt(chars.length)]]
      .join();
}

/// ID của tài liệu; tài liệu cũ chưa có thì cấp và ghi vào file.
Future<String> docId(String path) async {
  final text =
      await folderChannel.invokeMethod<String>('read', {'name': path});
  final json = jsonDecode(text!) as Map<String, dynamic>;
  final old = json['id'];
  if (old is String) return old;
  final id = newId();
  await folderChannel.invokeMethod(
      'write', {'name': path, 'text': jsonEncode({...json, 'id': id})});
  return id;
}

/// Tạo tài liệu trống, trả về đường dẫn (trùng tên thì được thêm số).
Future<String> createDoc(String dir, String title) async =>
    (await folderChannel.invokeMethod<String>('create', {
      'name': joinPath(dir, '$title$docExtension'),
      'text': jsonEncode(
          {'id': newId(), 'title': title, 'body': '', 'content': null}),
    }))!;

/// Chuyển file của bản cũ (lưu riêng trong app) sang thư mục đã chọn.
/// Chỉ xóa bản cũ của file nào đã chép xong.
Future<void> migrate(Directory old, [String into = '']) async {
  if (!old.existsSync()) return;
  for (final entry in old.listSync(followLinks: false)) {
    final name = entry.path.split(Platform.pathSeparator).last;
    if (entry is Directory) {
      final to = await folderChannel
          .invokeMethod<String>('mkdir', {'name': joinPath(into, name)});
      await migrate(entry, to!);
      if (entry.listSync().isEmpty) entry.deleteSync();
    } else if (entry is File) {
      await folderChannel.invokeMethod(
          'import', {'name': joinPath(into, name), 'source': entry.path});
      entry.deleteSync();
    }
  }
}

String formatSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }
  return '${(bytes / 1024 / 1024 / 1024).toStringAsFixed(1)} GB';
}
