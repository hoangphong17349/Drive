import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final docs = await getApplicationDocumentsDirectory();
  runApp(DriveApp(oldFiles: Directory('${docs.path}/drive')));
}

class DriveApp extends StatelessWidget {
  const DriveApp({super.key, this.oldFiles});

  /// Nơi bản cũ lưu file, để chuyển sang thư mục đã chọn.
  final Directory? oldFiles;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Drive',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.green),
      home: FolderPage(oldFiles: oldFiles),
    );
  }
}

class FolderPage extends StatefulWidget {
  const FolderPage({super.key, this.dir = '', this.oldFiles});

  /// Đường dẫn trong thư mục đã chọn, "" là ngoài cùng.
  final String dir;
  final Directory? oldFiles;

  @override
  State<FolderPage> createState() => _FolderPageState();
}

class _FolderPageState extends State<FolderPage> {
  String _query = '';
  bool _searching = false;
  bool _busy = false;
  bool _needsFolder = false;
  List<Item>? _items;
  int _loads = 0;
  Future<void>? _migrating;

  late final AppLifecycleListener _lifecycle;

  bool get _isRoot => widget.dir.isEmpty;

  @override
  void initState() {
    super.initState();
    // Quay lại app thì tải lại, để thấy thay đổi từ app khác.
    _lifecycle = AppLifecycleListener(onResume: _load);
    _load();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _message(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text)));

  Future<void> _load() async {
    final load = ++_loads;
    try {
      if (!(await folderChannel.invokeMethod<bool>('hasFolder') ?? false)) {
        if (mounted) setState(() => _needsFolder = true);
        return;
      }
      await _moveOldFiles();
      final items = await listItems(widget.dir, query: _query);
      // Bỏ kết quả cũ nếu đã có lần tải mới hơn.
      if (!mounted || load != _loads) return;
      setState(() {
        _items = items;
        _needsFolder = false;
      });
    } on PlatformException catch (e) {
      if (!mounted || load != _loads) return;
      setState(() {
        _items = [];
        _needsFolder = _isRoot;
      });
      _message('Lỗi thư mục: ${e.message}');
    }
  }

  Future<void> _moveOldFiles() async {
    final old = widget.oldFiles;
    if (old == null) return;
    try {
      await (_migrating ??= migrate(old));
    } catch (_) {
      if (mounted) _message('Chưa chuyển hết file cũ, sẽ thử lại sau');
    } finally {
      _migrating = null;
    }
  }

  Future<void> _pick() async {
    if (await folderChannel.invokeMethod<bool>('pickFolder') ?? false) {
      setState(() => _items = null);
      await _load();
    }
  }

  /// Chạy một thao tác file, báo lỗi nếu hỏng rồi tải lại danh sách.
  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on PlatformException catch (e) {
      if (mounted) _message('Lỗi: ${e.message}');
    }
    if (mounted) await _load();
  }

  Future<String?> _askName(String title, [String initial = '']) =>
      showDialog<String>(
        context: context,
        builder: (_) => NameDialog(title: title, initial: initial),
      );

  bool _taken(String name) =>
      _items?.any((i) => i.name.toLowerCase() == name.toLowerCase()) ?? false;

  Future<void> _newDoc() async {
    final title = await _askName('Tài liệu mới');
    if (title == null || !mounted) return;
    await _run(() async => _openInDocs(await createDoc(widget.dir, title)));
  }

  Future<void> _newFolder() async {
    final name = await _askName('Thư mục mới');
    if (name == null || !mounted) return;
    if (_taken(name)) return _message('Đã có tên này');
    await _run(() => folderChannel
        .invokeMethod('mkdir', {'name': joinPath(widget.dir, name)}));
  }

  Future<void> _upload() async {
    final files = await FilePicker.pickFiles();
    if (files.isEmpty || !mounted) return;
    setState(() => _busy = true);
    await _run(() async {
      for (final file in files) {
        final path = file.path;
        if (path != null) {
          await folderChannel.invokeMethod('import',
              {'name': joinPath(widget.dir, file.name), 'source': path});
        }
      }
    });
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _openInDocs(String path) async {
    final ok =
        await folderChannel.invokeMethod<bool>('openInDocs', {'name': path});
    if (ok != true && mounted) _message('Chưa cài app Soạn thảo bản mới');
  }

  Future<void> _open(Item item) async {
    if (item.isDir) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => FolderPage(dir: item.path)),
      );
      if (mounted) await _load();
      return;
    }
    try {
      if (item.isDoc) return await _openInDocs(item.path);
      final ok = await folderChannel
          .invokeMethod<bool>('open', {'name': item.path});
      if (ok != true && mounted) {
        _message('Không mở được: chưa có app đọc loại file này');
      }
    } on PlatformException catch (e) {
      if (mounted) _message('Lỗi: ${e.message}');
    }
  }

  Future<void> _rename(Item item) async {
    var name = await _askName('Đổi tên', item.label);
    if (name == null || !mounted) return;
    if (item.isDoc) name = '$name$docExtension';
    if (name == item.name) return;
    await _run(() => folderChannel
        .invokeMethod('rename', {'name': item.path, 'to': name}));
  }

  Future<void> _move(Item item) async {
    final List<String> targets;
    try {
      targets = await moveTargets(item);
    } on PlatformException catch (e) {
      if (mounted) _message('Lỗi: ${e.message}');
      return;
    }
    if (!mounted) return;
    if (targets.isEmpty) return _message('Chưa có thư mục nào khác');
    final to = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text('Chuyển "${item.label}" tới'),
        children: [
          for (final dir in targets)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, dir),
              child: Row(children: [
                const Icon(Icons.folder),
                const SizedBox(width: 12),
                Expanded(child: Text(dir.isEmpty ? 'Drive của tôi' : dir)),
              ]),
            ),
        ],
      ),
    );
    if (to == null || !mounted) return;
    await _run(() => folderChannel
        .invokeMethod('move', {'name': item.path, 'to': to}));
  }

  Future<void> _copyId(Item item) async {
    try {
      final id = await docId(item.path);
      await Clipboard.setData(ClipboardData(text: id));
      if (mounted) _message('Đã sao chép ID: $id');
    } catch (_) {
      if (mounted) _message('Không lấy được ID của tài liệu này');
    }
  }

  Future<void> _delete(Item item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
            item.isDir ? 'Xóa thư mục và mọi thứ bên trong?' : 'Xóa file?'),
        content: Text('${item.label}\n\nFile sẽ bị xóa khỏi máy.'),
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
    await _run(
        () => folderChannel.invokeMethod('delete', {'name': item.path}));
  }

  void _addMenu() {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) {
        Widget option(IconData icon, String text, VoidCallback action) =>
            ListTile(
              leading: Icon(icon),
              title: Text(text),
              onTap: () {
                Navigator.pop(sheet);
                action();
              },
            );
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              option(Icons.note_add_outlined, 'Tài liệu mới', _newDoc),
              option(Icons.create_new_folder_outlined, 'Thư mục mới',
                  _newFolder),
              option(Icons.upload_file, 'Thêm file từ máy', _upload),
            ],
          ),
        );
      },
    );
  }

  Widget _tile(Item item) {
    final details = [
      // Khi tìm kiếm thì cho biết file nằm ở đâu.
      if (_query.isNotEmpty && item.path.contains('/'))
        item.path.substring(0, item.path.lastIndexOf('/')),
      if (!item.isDir) formatSize(item.size),
    ].join(' · ');
    return ListTile(
      leading: Icon(item.isDir
          ? Icons.folder
          : item.isDoc
              ? Icons.description
              : Icons.insert_drive_file_outlined),
      title: Text(item.label, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: details.isEmpty ? null : Text(details),
      trailing: PopupMenuButton<String>(
        onSelected: (v) => switch (v) {
          'rename' => _rename(item),
          'move' => _move(item),
          'id' => _copyId(item),
          _ => _delete(item),
        },
        itemBuilder: (_) => [
          if (item.isDoc)
            const PopupMenuItem(value: 'id', child: Text('Sao chép ID')),
          const PopupMenuItem(value: 'rename', child: Text('Đổi tên')),
          const PopupMenuItem(value: 'move', child: Text('Di chuyển')),
          const PopupMenuItem(value: 'delete', child: Text('Xóa')),
        ],
      ),
      onTap: () => _open(item),
    );
  }

  Widget _body() {
    if (_needsFolder) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Chọn thư mục làm trang chính, ví dụ Documents/SoanThao.\n'
                'Hãy chọn cùng thư mục với app Soạn thảo.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                  onPressed: _pick, child: const Text('Chọn thư mục')),
            ],
          ),
        ),
      );
    }
    final items = _items;
    if (items == null) return const Center(child: CircularProgressIndicator());
    if (items.isEmpty) {
      return Center(
          child: Text(_query.isEmpty ? 'Bấm + để thêm' : 'Không tìm thấy'));
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 88),
      itemCount: items.length,
      itemBuilder: (_, i) => _tile(items[i]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                autofocus: true,
                decoration: const InputDecoration(
                    hintText: 'Tìm theo tên...', border: InputBorder.none),
                onChanged: (v) {
                  _query = v;
                  _load();
                },
              )
            : Text(_isRoot
                ? 'Drive của tôi'
                : widget.dir.substring(widget.dir.lastIndexOf('/') + 1)),
        actions: [
          if (!_needsFolder)
            IconButton(
              icon: Icon(_searching ? Icons.close : Icons.search),
              onPressed: () {
                setState(() {
                  _searching = !_searching;
                  _query = '';
                });
                _load();
              },
            ),
          if (_isRoot && !_searching)
            IconButton(
                onPressed: _pick,
                tooltip: 'Đổi thư mục',
                icon: const Icon(Icons.folder_open)),
        ],
      ),
      body: Column(
        children: [
          if (_busy) const LinearProgressIndicator(),
          Expanded(child: _body()),
        ],
      ),
      floatingActionButton: _needsFolder || _items == null
          ? null
          : FloatingActionButton(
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
    final error = checkName(_input.text);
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
