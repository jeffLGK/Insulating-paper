import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tint_app/data/models/tint_product.dart';
import 'package:tint_app/features/cert_search/cert_search_screen.dart';

void main() {
  const product = TintProduct(
    brand: 'UShield U盾',
    model: 'SKY S-70',
    certNumber: '尚宇先進應材股份有限公司_UShield U盾_SKY S-70',
    visibleLight: '70%以上',
    standard: '專業機構印製或申請者自行烙印',
  );

  for (final (width, scale) in [(320.0, 1.3), (402.0, 1.0), (402.0, 1.3)]) {
    testWidgets('序號查詢結果卡片不溢出（寬 $width、字級 $scale）', (t) async {
      t.view.physicalSize = Size(width, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: const [CertResultCard(product: product)],
          ),
        ),
      ));
      expect(t.takeException(), isNull);
      expect(find.textContaining('認證號：'), findsOneWidget);
      final chip = t.getRect(find.textContaining('標示方式'));
      expect(chip.right, lessThanOrEqualTo(width - 16));
    });
  }
}
