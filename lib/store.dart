import 'dart:io';

/// Thao tác với file và thư mục trong kho của app.
class DriveStore {
  DriveStore(this.root) {
    root.createSync(recursive: true);
  }

  final Directory root;

  static String nameOf(FileSystemEntity e) =>
      e.path.split(Platform.pathSeparator).last;

  /// Thư mục xếp trước, sau đó theo tên. Có [query] thì tìm cả thư mục con.
  List<FileSystemEntity> list(Directory dir, {String query = ''}) {
    final q = query.trim().toLowerCase();
    final items = dir
        .listSync(recursive: q.isNotEmpty, followLinks: false)
        .where((e) => nameOf(e).toLowerCase().contains(q))
        .toList();
    items.sort((a, b) {
      if ((a is Directory) != (b is Directory)) return a is Directory ? -1 : 1;
      return nameOf(a).toLowerCase().compareTo(nameOf(b).toLowerCase());
    });
    return items;
  }

  /// Trả về lỗi nếu tên không dùng được, ngược lại trả về null.
  static String? checkName(String name) {
    final n = name.trim();
    if (n.isEmpty) return 'Tên không được để trống';
    if (n == '.' || n == '..' || n.contains('/') || n.contains('\\')) {
      return 'Tên không hợp lệ';
    }
    return null;
  }

  bool _exists(String path) =>
      FileSystemEntity.typeSync(path) != FileSystemEntityType.notFound;

  /// Trùng tên thì thêm số: "a.txt" thành "a (1).txt".
  String freePath(Directory dir, String name) {
    var path = '${dir.path}/$name';
    final dot = name.lastIndexOf('.');
    final base = dot > 0 ? name.substring(0, dot) : name;
    final ext = dot > 0 ? name.substring(dot) : '';
    for (var i = 1; _exists(path); i++) {
      path = '${dir.path}/$base ($i)$ext';
    }
    return path;
  }

  void createFolder(Directory dir, String name) =>
      Directory(freePath(dir, name.trim())).createSync();

  void rename(FileSystemEntity item, String name) {
    if (name.trim() == nameOf(item)) return;
    item.renameSync(freePath(item.parent, name.trim()));
  }

  void delete(FileSystemEntity item) => item.deleteSync(recursive: true);

  Future<void> import(Directory dir, String sourcePath, String name) =>
      File(sourcePath).copy(freePath(dir, name));
}

String formatSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }
  return '${(bytes / 1024 / 1024 / 1024).toStringAsFixed(1)} GB';
}
