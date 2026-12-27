import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tint_app/features/home/about_section.dart';

void main() {
  Widget host(double scale, Brightness b) => MaterialApp(
        theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
                seedColor: const Color(0xFF1A73E8), brightness: b)),
        home: MediaQuery(
          data: MediaQueryData(
              size: const Size(320, 480), textScaler: TextScaler.linear(scale)),
          child: const AlertDialog(scrollable: true, content: AboutSection()),
        ),
      );

  testWidgets('顯示非官方聲明、聯絡 Email 與隱私權政策', (t) async {
    await t.pumpWidget(host(1, Brightness.light));
    expect(find.text(kUnofficialNotice), findsOneWidget);
    expect(find.textContaining(kContactEmail), findsOneWidget);
    expect(find.text('隱私權政策'), findsOneWidget);
  });

  testWidgets('小螢幕加特大字體不會跑版', (t) async {
    t.view.physicalSize = const Size(320, 480);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(1.3, Brightness.dark));
    expect(t.takeException(), isNull);
  });

  testWidgets('無法開啟郵件時改為複製 Email', (t) async {
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') {
        copied = (c.arguments as Map)['text'] as String;
      }
      return null;
    });
    await t.pumpWidget(host(1, Brightness.light));
    await t.tap(find.textContaining(kContactEmail));
    // 等待未實作的平台通道真正回應
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)));
    await t.pumpAndSettle();
    expect(copied, kContactEmail);
    expect(find.textContaining('已複製'), findsOneWidget);
  });
}
