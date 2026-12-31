import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';

import 'docs_page.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final docs = await getApplicationDocumentsDirectory();
  runApp(DriveApp(store: DriveStore(Directory('${docs.path}/drive'))));
}

class DriveApp extends StatelessWidget {
  const DriveApp({super.key, required this.store});

  final DriveStore store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Drive',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.green),
      home: FolderPage(store: store, folder: store.root),
    );
  }
}

class FolderPage extends StatefulWidget {
  const FolderPage({super.key, required this.store, required this.folder});

  final DriveStore store;
  final Directory folder;

  @override
  State<FolderPage> createState() => _FolderPageState();
}

class _FolderPageState extends State<FolderPage> {
  String _query = '';
  bool _searching = false;
  bool _busy = false;

  DriveStore get _store => widget.store;

  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Quay lại app thì tải lại, để thấy file app Docs vừa gửi.
    _lifecycle = AppLifecycleListener(onResume: () => setState(() {}));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _message(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text)));

  /// Chạy một thao tác file, báo lỗi nếu hỏng rồi tải lại danh sách.
  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on FileSystemException catch (e) {
      if (mounted) _message('Lỗi: ${e.osError?.message ?? e.message}');
    }
    if (mounted) setState(() {});
  }

  Future<String?> _askName(String title, [String initial = '']) =>
      showDialog<String>(
        context: context,
        builder: (_) => NameDialog(title: title, initial: initial),
      );

  Future<void> _newFolder() async {
    final name = await _askName('Thư mục mới');
    if (name == null || !mounted) return;
    await _run(() async => _store.createFolder(widget.folder, name));
  }

  Future<void> _upload() async {
    final files = await FilePicker.pickFiles();
    if (files.isEmpty || !mounted) return;
    setState(() => _busy = true);
    await _run(() async {
      for (final file in files) {
        final path = file.path;
        if (path != null) {
          await _store.import(widget.folder, path, file.name);
        }
      }
    });
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _open(FileSystemEntity item) async {
    if (item is Directory) {
      await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => FolderPage(store: _store, folder: item)),
      );
      if (mounted) setState(() {});
      return;
    }
    final result = await OpenFile.open(item.path);
    if (result.type != ResultType.done && mounted) {
      _message('Không mở được: chưa có app đọc loại file này');
    }
  }

  Future<void> _rename(FileSystemEntity item) async {
    final name = await _askName('Đổi tên', DriveStore.nameOf(item));
    if (name == null || !mounted) return;
    await _run(() async => _store.rename(item, name));
  }

  Future<void> _delete(FileSystemEntity item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(item is Directory
            ? 'Xóa thư mục và mọi thứ bên trong?'
            : 'Xóa file?'),
        content: Text(DriveStore.nameOf(item)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Hủy')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Xóa')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(() async => _store.delete(item));
  }

  void _addMenu() {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.create_new_folder_outlined),
              title: const Text('Thư mục mới'),
              onTap: () {
                Navigator.pop(sheet);
                _newFolder();
              },
            ),
            ListTile(
              leading: const Icon(Icons.upload_file),
              title: const Text('Thêm file từ máy'),
              onTap: () {
                Navigator.pop(sheet);
                _upload();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(FileSystemEntity item) {
    final isFolder = item is Directory;
    return ListTile(
      leading: Icon(isFolder ? Icons.folder : Icons.insert_drive_file_outlined),
      title: Text(DriveStore.nameOf(item),
          maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: item is File ? Text(formatSize(item.lengthSync())) : null,
      trailing: PopupMenuButton<String>(
        onSelected: (v) => v == 'rename' ? _rename(item) : _delete(item),
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'rename', child: Text('Đổi tên')),
          PopupMenuItem(value: 'delete', child: Text('Xóa')),
        ],
      ),
      onTap: () => _open(item),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isRoot = widget.folder.path == _store.root.path;
    final exists = widget.folder.existsSync();
    final items = exists
        ? _store.list(widget.folder, query: _query)
        : <FileSystemEntity>[];
    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                autofocus: true,
                decoration: const InputDecoration(
                    hintText: 'Tìm theo tên...', border: InputBorder.none),
                onChanged: (v) => setState(() => _query = v),
              )
            : Text(isRoot ? 'Drive của tôi' : DriveStore.nameOf(widget.folder)),
        actions: [
          IconButton(
            icon: Icon(_searching ? Icons.close : Icons.search),
            onPressed: () => setState(() {
              _searching = !_searching;
              _query = '';
            }),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_busy) const LinearProgressIndicator(),
          if (isRoot && !_searching)
            ListTile(
              leading: const Icon(Icons.folder_shared),
              title: const Text('Tài liệu Docs'),
              subtitle: const Text('Thư mục chung với app Soạn thảo'),
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const DocsPage())),
            ),
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Text(_query.isEmpty
                        ? 'Bấm + để thêm file hoặc thư mục'
                        : 'Không tìm thấy'))
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 88),
                    itemCount: items.length,
                    itemBuilder: (_, i) => _tile(items[i]),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _busy ? null : _addMenu,
        child: const Icon(Icons.add),
      ),
    );
  }
}

class NameDialog extends StatefulWidget {
  const NameDialog({super.key, required this.title, this.initial = ''});

  final String title;
  final String initial;

  @override
  State<NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<NameDialog> {
  late final _input = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _submit() {
    final error = DriveStore.checkName(_input.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context, _input.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _input,
        autofocus: true,
        decoration: InputDecoration(errorText: _error),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('Hủy')),
        TextButton(onPressed: _submit, child: const Text('Xong')),
      ],
    );
  }
}
