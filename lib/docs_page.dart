import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'store.dart';

const folderChannel = MethodChannel('folder');
const _ext = '.sdoc';

/// Các tài liệu trong thư mục chung với app Docs.
class DocsPage extends StatefulWidget {
  const DocsPage({super.key});

  @override
  State<DocsPage> createState() => _DocsPageState();
}

class _DocsPageState extends State<DocsPage> {
  late final AppLifecycleListener _lifecycle;
  List<Map<dynamic, dynamic>>? _files;
  bool _needsFolder = false;

  @override
  void initState() {
    super.initState();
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
    try {
      if (!(await folderChannel.invokeMethod<bool>('hasFolder') ?? false)) {
        if (mounted) setState(() => _needsFolder = true);
        return;
      }
      final files = (await folderChannel
          .invokeListMethod<Map<dynamic, dynamic>>('list'))!;
      files.sort(
          (a, b) => (b['modified'] as int).compareTo(a['modified'] as int));
      if (mounted) {
        setState(() {
          _files = files;
          _needsFolder = false;
        });
      }
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() => _needsFolder = true);
      _message('Lỗi thư mục: ${e.message}');
    }
  }

  Future<void> _pick() async {
    if (await folderChannel.invokeMethod<bool>('pickFolder') ?? false) {
      await _load();
    }
  }

  Future<void> _open(String name) async {
    final ok =
        await folderChannel.invokeMethod<bool>('openInDocs', {'name': name});
    if (ok != true && mounted) _message('Chưa cài app Soạn thảo bản mới');
  }

  Future<void> _change(String method, Map<String, String> args) async {
    try {
      await folderChannel.invokeMethod(method, args);
    } on PlatformException catch (e) {
      if (mounted) _message('Lỗi: ${e.message}');
    }
    await _load();
  }

  Future<void> _rename(String name) async {
    var text = name.substring(0, name.length - _ext.length);
    final input = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Đổi tên'),
        content: TextFormField(
          initialValue: text,
          autofocus: true,
          onChanged: (v) => text = v,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Hủy')),
          TextButton(
              onPressed: () => Navigator.pop(context, text.trim()),
              child: const Text('Xong')),
        ],
      ),
    );
    if (input == null || !mounted) return;
    final error = DriveStore.checkName(input);
    final to = '$input$_ext';
    if (error != null) return _message(error);
    if (to == name) return;
    if (_files!.any(
        (f) => (f['name'] as String).toLowerCase() == to.toLowerCase())) {
      return _message('Đã có tài liệu tên này');
    }
    await _change('rename', {'name': name, 'to': to});
  }

  Future<void> _delete(String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa tài liệu? (cũng mất trong app Soạn thảo)'),
        content: Text(name),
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
    if (ok == true && mounted) await _change('delete', {'name': name});
  }

  Widget _body() {
    if (_needsFolder) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Chọn đúng thư mục đã chọn trong app Soạn thảo'),
            const SizedBox(height: 16),
            FilledButton(onPressed: _pick, child: const Text('Chọn thư mục')),
          ],
        ),
      );
    }
    final files = _files;
    if (files == null) return const Center(child: CircularProgressIndicator());
    if (files.isEmpty) return const Center(child: Text('Chưa có tài liệu'));
    return ListView(
      children: [
        for (final f in files)
          ListTile(
            leading: const Icon(Icons.description),
            title: Text((f['name'] as String)
                .substring(0, (f['name'] as String).length - _ext.length)),
            subtitle: Text(formatSize(f['size'] as int)),
            onTap: () => _open(f['name'] as String),
            trailing: PopupMenuButton<String>(
              onSelected: (v) => v == 'rename'
                  ? _rename(f['name'] as String)
                  : _delete(f['name'] as String),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'rename', child: Text('Đổi tên')),
                PopupMenuItem(value: 'delete', child: Text('Xóa')),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tài liệu Docs'),
        actions: [
          IconButton(
              onPressed: _pick,
              tooltip: 'Đổi thư mục',
              icon: const Icon(Icons.folder_open)),
        ],
      ),
      body: _body(),
    );
  }
}
