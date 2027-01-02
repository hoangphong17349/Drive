import 'dart:io';

import 'package:drive/main.dart';
import 'package:drive/store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final texts = <String, String>{};

/// Giả lập thư mục đã chọn: đường dẫn -> là thư mục hay không.
Map<String, bool> fakeFolder(List<String> opened) {
  TestWidgetsFlutterBinding.ensureInitialized();
  final files = <String, bool>{};
  texts.clear();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(folderChannel, (call) async {
    final args = (call.arguments ?? {}) as Map;
    final name = args['name'] as String?;
    String parent(String p) =>
        p.contains('/') ? p.substring(0, p.lastIndexOf('/')) : '';
    switch (call.method) {
      case 'hasFolder':
        return true;
      case 'list':
        final dir = args['dir'] as String;
        return [
          for (final e in files.entries)
            if (args['recursive'] == true || parent(e.key) == dir)
              {'name': e.key, 'dir': e.value, 'size': 1, 'modified': 0}
        ];
      case 'mkdir':
        files[name!] = true;
        return name;
      case 'read':
        return texts[name];
      case 'write' || 'create' || 'import':
        if (args['text'] != null) texts[name!] = args['text'] as String;
        files[name!] = false;
        return name;
      case 'rename':
        files[joinPath(parent(name!), args['to'] as String)] =
            files.remove(name)!;
      case 'move':
        final base = name!.substring(name.lastIndexOf('/') + 1);
        files[joinPath(args['to'] as String, base)] = files.remove(name)!;
      case 'delete':
        files.remove(name);
      case 'openInDocs':
        opened.add(name!);
        return true;
    }
    return null;
  });
  return files;
}

void main() {
  late Map<String, bool> files;
  final opened = <String>[];
  setUp(() {
    opened.clear();
    files = fakeFolder(opened);
  });

  Future<void> add(WidgetTester tester, String option, String name) async {
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text(option));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), name);
    await tester.tap(find.text('Xong'));
    await tester.pumpAndSettle();
  }

  testWidgets('tạo thư mục, tạo tài liệu bên trong', (tester) async {
    await tester.pumpWidget(const DriveApp());
    await tester.pumpAndSettle();
    await add(tester, 'Thư mục mới', 'Học');
    await tester.tap(find.text('Học'));
    await tester.pumpAndSettle();
    await add(tester, 'Tài liệu mới', 'Toán');

    expect(files, {'Học': true, 'Học/Toán.sdoc': false});
    expect(opened, ['Học/Toán.sdoc']);
    expect(find.text('Toán'), findsOneWidget);
  });

  testWidgets('đổi tên giữ đuôi, xóa', (tester) async {
    files['A.sdoc'] = false;
    await tester.pumpWidget(const DriveApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đổi tên'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'B');
    await tester.tap(find.text('Xong'));
    await tester.pumpAndSettle();
    expect(files.keys, ['B.sdoc']);

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Xóa'));
    await tester.pumpAndSettle();
    expect(files, isEmpty);
  });

  testWidgets('di chuyển tài liệu vào thư mục', (tester) async {
    files['Học'] = true;
    files['A.sdoc'] = false;
    await tester.pumpWidget(const DriveApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PopupMenuButton<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Di chuyển'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(SimpleDialogOption, 'Học'));
    await tester.pumpAndSettle();

    expect(files, {'Học': true, 'Học/A.sdoc': false});
    expect(find.text('A'), findsNothing);
  });

  testWidgets('chọn nhiều rồi di chuyển, xóa', (tester) async {
    files['Học'] = true;
    files['A.sdoc'] = false;
    files['B.sdoc'] = false;
    files['C.sdoc'] = false;
    await tester.pumpWidget(const DriveApp());
    await tester.pumpAndSettle();
    await tester.longPress(find.text('A'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('B'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Di chuyển'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(SimpleDialogOption, 'Học'));
    await tester.pumpAndSettle();
    expect(files, {
      'Học': true,
      'Học/A.sdoc': false,
      'Học/B.sdoc': false,
      'C.sdoc': false,
    });

    await tester.longPress(find.text('C'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Chọn tất cả'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Xóa'));
    await tester.pumpAndSettle();
    expect(find.text('Xóa 2 mục?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Xóa'));
    await tester.pumpAndSettle();
    expect(files.containsKey('C.sdoc'), false);
    expect(files.containsKey('Học'), false);
  });

  testWidgets('đặt màu thư mục, đổi tên vẫn giữ màu', (tester) async {
    files['Học'] = true;
    await tester.pumpWidget(const DriveApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Màu thư mục'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Đỏ'));
    await tester.pumpAndSettle();
    expect(await readColors(), {'Học': 'Đỏ'});
    expect(find.text(colorsFile), findsNothing);
    expect(tester.widget<Icon>(find.byIcon(Icons.folder)).color, Colors.red);

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đổi tên'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Làm');
    await tester.tap(find.text('Xong'));
    await tester.pumpAndSettle();
    expect(await readColors(), {'Làm': 'Đỏ'});
  });

  test('màu đi theo thư mục con', () async {
    await setColors(['a', 'a/b', 'ab'], 'Tím');
    await moveColors('a', 'x/a');
    expect(await readColors(), {'x/a': 'Tím', 'x/a/b': 'Tím', 'ab': 'Tím'});
    await moveColors('x', null);
    expect(await readColors(), {'ab': 'Tím'});
  });

  test('cấp ID một lần, tài liệu mới có sẵn ID', () async {
    texts['A.sdoc'] = '{"title":"A","body":"x","content":null}';
    final id = await docId('A.sdoc');
    expect(id, hasLength(10));
    expect(await docId('A.sdoc'), id);
    expect(texts['A.sdoc'], contains('"body":"x"'));

    await createDoc('', 'B');
    expect(texts['B.sdoc'], contains('"id":"'));
  });

  test('chuyển file cũ sang thư mục chung', () async {
    final old = Directory.systemTemp.createTempSync('drive');
    Directory('${old.path}/Ảnh').createSync();
    File('${old.path}/Ảnh/mèo.jpg').writeAsStringSync('x');
    await migrate(old);

    expect(files, {'Ảnh': true, 'Ảnh/mèo.jpg': false});
    expect(old.listSync(), isEmpty);
    old.deleteSync();
  });

  test('chặn tên xấu', () {
    expect(checkName('../x'), isNotNull);
    expect(checkName('  '), isNotNull);
    expect(checkName('Toán'), isNull);
  });
}
