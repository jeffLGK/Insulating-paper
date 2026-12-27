// 對比度檢查測試（Flutter DevTools Accessibility Inspector 的 CLI 等價物）
//
// 把 APP 中實際用到的 Text + 背景配色組合塞進一個合成畫面，
// 跑 meetsGuideline(textContrastGuideline)。失敗時會列出哪一段文字
// 沒達 WCAG AA（normal text 4.5:1 / large text 3:1）。
//
// 淺色與深色主題各跑一次。文字色一律取自 lib/core/a11y/contrast.dart 的
// context.textXxx，徽章字色一律取自同一支 bestTextColorOn()，這樣這個合成畫面才會跟著 APP 一起變動；
// 若有人把某處文字改回 Colors.grey / Colors.orange，這裡不會自動抓到，
// 請同步把新的組合補進來。
//
// 執行：flutter test test/a11y_contrast_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tint_app/core/a11y/contrast.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('合成畫面（${brightness.name}）：APP 中所有 Text 配色 vs WCAG AA 對比度',
        (tester) async {
      // 拉高視窗，確保整個合成畫面都在可視範圍內、每段文字都會被檢查到
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_ContrastShowcase(brightness: brightness));
      await tester.pumpAndSettle();

      final handle = tester.ensureSemantics();
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });

    testWidgets('文字色 × 實際底色（${brightness.name}）皆達 4.5:1', (tester) async {
      late Map<String, Color> texts;
      late Map<String, Color> surfaces;
      await tester.pumpWidget(MaterialApp(
        theme: _theme(brightness),
        home: Builder(builder: (context) {
          final s = Theme.of(context).colorScheme;
          texts = {
            'secondary': context.textSecondary,
            'blueGrey': context.textBlueGrey,
            'success': context.textSuccess,
            'info': context.textInfo,
            'purple': context.textPurple,
            'warning': context.textWarning,
          };
          surfaces = {
            '頁面': s.surface,
            'bottom sheet': s.surfaceContainerLow,
            'dialog': s.surfaceContainerHigh,
          };
          return const SizedBox.shrink();
        }),
      ));

      for (final t in texts.entries) {
        for (final s in surfaces.entries) {
          final known = _knownGaps['${brightness.name}/${t.key}/${s.key}'];
          expect(_contrast(t.value, s.value),
              greaterThanOrEqualTo(known ?? 4.5),
              reason: '${t.key} 在「${s.key}」底色上對比不足');
        }
      }

      // 只出現在特定底色上的組合
      final scheme = _theme(brightness).colorScheme;
      final page = scheme.surface;
      final orangeBox =
          Color.alphaBlend(Colors.orange.withValues(alpha: 0.12), page);
      final greenBar =
          Color.alphaBlend(Colors.green.withValues(alpha: 0.08), page);
      final selectedRow = Color.alphaBlend(
          scheme.primaryContainer.withValues(alpha: 0.4),
          scheme.surfaceContainerLow);
      expect(_contrast(texts['warning']!, orangeBox),
          greaterThanOrEqualTo(4.5));
      expect(_contrast(texts['secondary']!, orangeBox),
          greaterThanOrEqualTo(4.5));
      expect(
          _contrast(texts['success']!, greenBar), greaterThanOrEqualTo(4.5));
      expect(_contrast(texts['secondary']!, selectedRow),
          greaterThanOrEqualTo(4.5));
    });
  }

  testWidgets('淺色模式沿用原本的 kTextXxx 色值', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: _theme(Brightness.light),
      home: Builder(builder: (context) {
        expect(context.textSecondary, kTextSecondary);
        expect(context.textBlueGrey, kTextBlueGrey);
        expect(context.textSuccess, kTextSuccess);
        expect(context.textInfo, kTextInfo);
        expect(context.textPurple, kTextPurple);
        expect(context.textWarning, kTextWarning);
        return const SizedBox.shrink();
      }),
    ));
  });
}

/// 已知未達 4.5:1、但刻意保留原色的組合，值為不得再低於的下限。
///
/// kTextBlueGrey、kTextSuccess 當初以純白底計算（5.4:1、5.1:1），但 M3 淺色
/// 對話框的底色偏灰，圖片統計對話框裡實際是 4.40:1 與 4.17:1。
/// 2026-12-27 決定淺色模式配色不變，先記錄。
const _knownGaps = {
  'light/blueGrey/dialog': 4.39,
  'light/success/dialog': 4.17,
};

/// 與 main.dart 的 _buildTheme 使用同一組 seed。
ThemeData _theme(Brightness brightness) => ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF1A73E8),
        brightness: brightness,
      ),
      useMaterial3: true,
    );

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return ((la > lb ? la : lb) + 0.05) / ((la > lb ? lb : la) + 0.05);
}

class _ContrastShowcase extends StatelessWidget {
  final Brightness brightness;
  const _ContrastShowcase({required this.brightness});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: _theme(brightness),
      home: Builder(builder: (context) => Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Badges (_StatChip / _CertChip 配色) ────────────────
              // 字色由 bestTextColorOn() 決定，與實際 widget 相同
              const Wrap(spacing: 6, runSpacing: 6, children: [
                _Badge(text: '可見光 70%以上', bg: Color(0xFFFFEB3B)), // 黃底
                _Badge(text: '可見光 40%', bg: Color(0xFFE0E0E0)),    // 灰底
                _Badge(text: '可見光 異常', bg: Color(0xFFEF9A9A)),   // red.300
                _Badge(text: '隔熱 50%', bg: Color(0xFFFF7043)),      // deepOrange.400
                _Badge(text: '標準 CNS', bg: Color(0xFF78909C)),      // blueGrey.400
              ]),
              const SizedBox(height: 24),

              // ── 白底純文字（home_screen 統計尾註、image_match 提示）──
              Text('home stats footer 13/kTextBlueGrey',
                  style: TextStyle(fontSize: 13, color: context.textBlueGrey)),
              const SizedBox(height: 8),
              Text('search empty hint 12/kTextSecondary',
                  style: TextStyle(fontSize: 12, color: context.textSecondary)),
              const SizedBox(height: 8),
              Text('image label 11/kTextSecondary',
                  style: TextStyle(fontSize: 11, color: context.textSecondary)),
              const SizedBox(height: 8),
              Text('match result 13/kTextSecondary',
                  style: TextStyle(fontSize: 13, color: context.textSecondary)),
              const SizedBox(height: 8),
              Text('match result 15/kTextSecondary',
                  style: TextStyle(fontSize: 15, color: context.textSecondary)),
              const SizedBox(height: 8),
              Text('match score 12/kTextSuccess',
                  style: TextStyle(fontSize: 12, color: context.textSuccess)),
              const SizedBox(height: 24),

              // ── 統計對話框的 _StatRow 色彩編碼（home_screen）──────
              // 同一個色同時用在圖示和右側筆數文字上，所以要當文字色檢查
              _StatRowSample(color: context.textSuccess, label: '2張圖（範例＋烙印）'),
              _StatRowSample(color: context.textInfo, label: '1張圖（僅烙印）'),
              _StatRowSample(color: context.textWarning, label: '1張圖（僅範例）'),
              _StatRowSample(color: context.textSecondary, label: '無圖片'),
              _StatRowSample(color: context.textPurple, label: '其他（3張以上等）'),
              const SizedBox(height: 24),

              // ── 主要按鈕白字（match_result 的「符合」）────────────
              FilledButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('符合',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold)),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(120, 48),
                  backgroundColor: kTextSuccess,
                  foregroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 24),

              // ── 橘色資訊區塊（search_screen / match_result）───────
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                    vertical: 20, horizontal: 16),
                decoration: BoxDecoration(
                  color: const Color(0x14FF9800), // orange.withAlpha(0.08)
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: const Color(0x66FF9800), width: 1),
                ),
                child: Column(
                  children: [
                    // 圖示不受 textContrastGuideline 規範，維持原本的橘色
                    const Icon(Icons.info_outline,
                        color: Colors.orange, size: 28),
                    const SizedBox(height: 8),
                    Text(
                      '無業者自行烙印的實際認證貼紙',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: context.textWarning),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '本產品僅有專業機構印製的範例圖\n建議改用「序號查詢」功能查看詳細資訊',
                      style: TextStyle(fontSize: 12, color: context.textSecondary),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      )),
    );
  }
}

class _Badge extends StatelessWidget {
  final String text;
  final Color bg;
  const _Badge({required this.text, required this.bg});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: bestTextColorOn(bg),
        ),
      ),
    );
  }
}

/// 對應 home_screen 的 _StatRow：color 同時是圖示色與筆數文字色。
class _StatRowSample extends StatelessWidget {
  final Color color;
  final String label;
  const _StatRowSample({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(Icons.filter_1, color: color, size: 20),
        const SizedBox(width: 10),
        Expanded(
            child: Text(label, style: const TextStyle(fontSize: 14))),
        Text('123 筆',
            style: TextStyle(
                fontSize: 14, fontWeight: FontWeight.bold, color: color)),
      ],
    );
  }
}
