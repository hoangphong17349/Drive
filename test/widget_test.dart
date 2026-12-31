import 'dart:io';

import 'package:drive/docs_page.dart';
import 'package:drive/main.dart';
import 'package:drive/store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory temp;
  late DriveStore store;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('drive');
    store = DriveStore(Directory('${temp.path}/root'));
  });
  tearDown(() => temp.deleteSync(recursive: true));

  test('thêm file trùng tên không ghi đè', () async {
    final source = File('${temp.path}/a.txt')..writeAsStringSync('abc');
    await store.import(store.root, source.path, 'a.txt');
    await store.import(store.root, source.path, 'a.txt');
    expect(store.list(store.root).map(DriveStore.nameOf),
        ['a (1).txt', 'a.txt']);
  });

  test('tìm được trong thư mục con, chặn tên xấu', () {
    store.createFolder(store.root, 'Ảnh');
    File('${store.root.path}/Ảnh/mèo.jpg').writeAsStringSync('x');
    expect(store.list(store.root, query: 'mèo'), hasLength(1));
    expect(DriveStore.checkName('../x'), isNotNull);
    expect(DriveStore.checkName('  '), isNotNull);
  });

  testWidgets('tạo, đổi tên và xóa thư mục', (tester) async {
    await tester.pumpWidget(DriveApp(store: store));

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thư mục mới'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Học');
    await tester.tap(find.text('Xong'));
    await tester.pumpAndSettle();
    expect(find.text('Học'), findsOneWidget);

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đổi tên'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Toán');
    await tester.tap(find.text('Xong'));
    await tester.pumpAndSettle();
    expect(find.text('Toán'), findsOneWidget);

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Xóa'));
    await tester.pumpAndSettle();
    expect(store.list(store.root), isEmpty);
  });

  testWidgets('hiện tài liệu chung và mở trong Docs', (tester) async {
    String? opened;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(folderChannel,
        (call) async {
      if (call.method == 'hasFolder') return true;
      if (call.method == 'list') {
        return [
          {'name': 'Toán.sdoc', 'size': 10, 'modified': 0}
        ];
      }
      if (call.method == 'openInDocs') opened = (call.arguments as Map)['name'];
      return true;
    });

    await tester.pumpWidget(DriveApp(store: store));
    await tester.tap(find.text('Tài liệu Docs'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toán'));
    await tester.pumpAndSettle();
    expect(opened, 'Toán.sdoc');
  });
}
