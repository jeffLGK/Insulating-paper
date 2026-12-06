// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:tint_app/core/database/app_database.dart';
import 'package:tint_app/main.dart';

void main() {
  // HomeScreen 在 initState 就會查產品筆數，所以 widget 測試同樣需要一個可用
  // 的資料庫，否則 pumpWidget 會拋 'databaseFactory not initialized'。
  // 用獨立的記憶體資料庫：不碰磁碟，也不會和其他測試檔互搶同一個檔案。
  sqfliteFfiInit();

  setUp(() {
    databaseFactory = databaseFactoryFfi;
    AppDatabase.debugDatabasePath = inMemoryDatabasePath;
  });

  testWidgets('App title displays correctly', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(
      const ProviderScope(
        child: TintApp(),
      ),
    );

    // 這裡不能用 pumpAndSettle()：首頁的 IndexedStack 會一次建立四個分頁，
    // 尚在載入的分頁顯示不定長度的 CircularProgressIndicator，它會無限排程
    // 下一個 frame（實測 hasScheduledFrame 恆為 true），pumpAndSettle 因此
    // 永遠等不到靜止狀態而逾時。改用有界的 pump 推進固定幾個 frame。
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // Verify that the app title is displayed.
    expect(find.text('認證隔熱紙查詢'), findsWidgets);
  });
}
