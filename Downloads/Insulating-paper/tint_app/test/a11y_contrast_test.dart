// 對比度檢查測試（Flutter DevTools Accessibility Inspector 的 CLI 等價物）
//
// 把 APP 中實際用到的 Text + 背景配色組合塞進一個合成畫面，
// 跑 meetsGuideline(textContrastGuideline)。失敗時會列出哪一段文字
// 沒達 WCAG AA（normal text 4.5:1 / large text 3:1）。
//
// 文字色一律取自 lib/core/a11y/contrast.dart 的常數，徽章字色一律取自
// 同一支 bestTextColorOn()，這樣這個合成畫面才會跟著 APP 一起變動；
// 若有人把某處文字改回 Colors.grey / Colors.orange，這裡不會自動抓到，
// 請同步把新的組合補進來。
//
// 執行：flutter test test/a11y_contrast_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tint_app/core/a11y/contrast.dart';

void main() {
  testWidgets('合成畫面：APP 中所有 Text 配色 vs WCAG AA 對比度', (tester) async {
    await tester.pumpWidget(const _ContrastShowcase());
    await tester.pumpAndSettle();

    final handle = tester.ensureSemantics();
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });
}

class _ContrastShowcase extends StatelessWidget {
  const _ContrastShowcase();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1A73E8),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: Scaffold(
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
              const Text('home stats footer 13/kTextBlueGrey',
                  style: TextStyle(fontSize: 13, color: kTextBlueGrey)),
              const SizedBox(height: 8),
              const Text('search empty hint 12/kTextSecondary',
                  style: TextStyle(fontSize: 12, color: kTextSecondary)),
              const SizedBox(height: 8),
              const Text('image label 11/kTextSecondary',
                  style: TextStyle(fontSize: 11, color: kTextSecondary)),
              const SizedBox(height: 8),
              const Text('match result 13/kTextSecondary',
                  style: TextStyle(fontSize: 13, color: kTextSecondary)),
              const SizedBox(height: 8),
              const Text('match result 15/kTextSecondary',
                  style: TextStyle(fontSize: 15, color: kTextSecondary)),
              const SizedBox(height: 8),
              const Text('match score 12/kTextSuccess',
                  style: TextStyle(fontSize: 12, color: kTextSuccess)),
              const SizedBox(height: 24),

              // ── 統計對話框的 _StatRow 色彩編碼（home_screen）──────
              // 同一個色同時用在圖示和右側筆數文字上，所以要當文字色檢查
              const _StatRowSample(color: kTextSuccess, label: '2張圖（範例＋烙印）'),
              const _StatRowSample(color: kTextInfo, label: '1張圖（僅烙印）'),
              const _StatRowSample(color: kTextWarning, label: '1張圖（僅範例）'),
              const _StatRowSample(color: kTextSecondary, label: '無圖片'),
              const _StatRowSample(color: kTextPurple, label: '其他（3張以上等）'),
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
                child: const Column(
                  children: [
                    // 圖示不受 textContrastGuideline 規範，維持原本的橘色
                    Icon(Icons.info_outline,
                        color: Colors.orange, size: 28),
                    SizedBox(height: 8),
                    Text(
                      '無業者自行烙印的實際認證貼紙',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: kTextWarning),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 4),
                    Text(
                      '本產品僅有專業機構印製的範例圖\n建議改用「序號查詢」功能查看詳細資訊',
                      style: TextStyle(fontSize: 12, color: kTextSecondary),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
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
