// LabelTextParser 規則測試：涵蓋 OCR 誤讀對應、廠牌特殊規則與回歸案例。
import 'package:flutter_test/flutter_test.dart';
import 'package:tint_app/core/ocr/label_text_parser.dart';

void main() {
  List<String> tk(String raw) => LabelTextParser.parse(raw).tokens;

  group('OCR 誤讀對應（邊界保護）', () {
    test('CPX46 → CLEARPLEX46（前綴取代仍生效）', () {
      expect(tk('Clear Plex\nCPX46'), contains('CLEARPLEX46'));
    });

    test('獨立 550 → S50', () {
      expect(tk('XYZ 550'), contains('S50'));
    });

    test('回歸：FSK BW550 不可被 550→S50 誤傷', () {
      final tokens = tk('FSK\nBW550 VLT>40');
      expect(tokens, contains('BW550'));
      expect(tokens, isNot(contains('BWS50')));
    });

    test('G570 → GS70', () {
      expect(tk('GREENWAY\nG570'), contains('GS70'));
    });
  });

  group('COSMI：底線還原為連字號', () {
    test('COSMI KT_50 → KT-50', () {
      expect(tk('COSMI\nKT_50'), contains('KT-50'));
    });
    test('非 COSMI 不受影響', () {
      // 其他廠牌的底線不應被改（這裡僅確認規則有品牌條件）
      expect(tk('OTHER\nAB_50'), isNot(contains('AB-50')));
    });
  });

  group('CAROYAL：系列裸數字補字母前綴', () {
    test('SUPREME 70 → SUPREME S7', () {
      final t = tk('CAROYAL\nSUPREME VLT 70');
      expect(t, containsAll(['SUPREME', 'S7']));
    });
    test('R.SUPREME 70 → RS7（須先於 SUPREME 規則）', () {
      expect(tk('CAROYAL\nR.SUPREME VLT 70'), contains('RS7'));
    });
    test('GLORY 45 → GLORY G45', () {
      expect(tk('CAROYAL\nGLORY VLT 45'), containsAll(['GLORY', 'G45']));
    });
    test('CAT 70 → CAT70', () {
      expect(tk('CAROYAL\nCAT 70'), contains('CAT70'));
    });
  });

  group('KORAAN：去除尾端獨立可見光數字', () {
    test('KN-N70 70 UP → 保留 KN-N70、移除尾端 70', () {
      final t = tk('KORAAN\nKN-N70 70 UP');
      expect(t, contains('KN-N70'));
      expect(t, isNot(contains('70')));
    });
    test('GIA50 40 UP → 保留 GIA50、移除尾端 40', () {
      final t = tk('KORAAN\nGIA50 40 UP');
      expect(t, contains('GIA50'));
      expect(t, isNot(contains('40')));
    });
  });

  group('DENO：點陣字體標貼（Deno CM50+ >40%）', () {
    test('DERNO → DENO，且濾掉 >40% 雜訊', () {
      final t = tk('Derno CMSO+ >4OX >402');
      expect(t, containsAll(['DENO', 'CMSO']));
      expect(t.any((x) => x.contains('40')), isFalse);
    });

    test('CMSO 經形近字容錯可對上 CM50+（達門檻 0.5）', () {
      final parsed = LabelTextParser.parse('Derno CMSO+ >4OX >402');
      expect(parsed.scoreProduct('DENO 丹龍', 'CM50+'), greaterThanOrEqualTo(0.5));
      expect(parsed.scoreProduct('DENO 丹龍', 'CM50'), greaterThanOrEqualTo(0.5));
    });

    test('同廠牌其他型號不應達門檻', () {
      final parsed = LabelTextParser.parse('Derno CMSO+ >4OX >402');
      expect(parsed.scoreProduct('DENO 丹龍', 'R70'), lessThan(0.5));
      expect(parsed.scoreProduct('DENO 丹龍', 'CT80'), lessThan(0.5));
    });
  });

  group('形近字容錯（O↔0、S↔5、I↔1、Z↔2、B↔8）', () {
    test('不同廠牌不會因容錯而誤判', () {
      final parsed = LabelTextParser.parse('Derno CMSO+');
      expect(parsed.scoreProduct('3M', 'SN70'), lessThan(0.5));
      expect(parsed.scoreProduct('V-KOOL', 'UXM70'), lessThan(0.5));
    });
  });

  group('DENO：廠牌與型號黏在一起（DernMTT5-50 >40）', () {
    const raw = 'DernMTT5-50 >40';

    test('DERN 前綴切開成 DENO + 型號', () {
      expect(tk(raw), containsAll(['DENO', 'MTT5-50']));
    });

    test('對上 DENO 丹龍 MT75-50', () {
      expect(LabelTextParser.parse(raw).scoreProduct('DENO 丹龍', 'MT75-50'),
          greaterThanOrEqualTo(0.5));
    });

    test('回歸：不可再誤判為 GREENWAY S50 / KDX TS 50', () {
      final parsed = LabelTextParser.parse(raw);
      expect(parsed.scoreProduct('GREENWAY FILM 格菱威隔熱紙', 'S50'),
          lessThan(0.5));
      expect(parsed.scoreProduct('KDX', 'TS 50'), lessThan(0.5));
    });

    test('DENOMT75-50 黏在一起也要切開', () {
      expect(tk('DENOMT75-50 >40'), containsAll(['DENO', 'MT75-50']));
    });
  });

  group('可見光率尾綴：只剝尾綴，不丟掉整個型號', () {
    test('ES50-50% → 保留 ES50', () {
      expect(tk('EZ SUN ES50-50%'), contains('ES50'));
    });

    test('FS-70M-75.1% → 保留 FS-70M', () {
      expect(tk('.FlexiShield. FS-70M-75.1%'), contains('FS-70M'));
    });

    test('ES50 的分數要高於同廠牌的 EV70R', () {
      final parsed = LabelTextParser.parse('EZ SUN ES50-50%');
      expect(parsed.scoreProduct('EZ SUN', 'ES50'),
          greaterThan(parsed.scoreProduct('EZ SUN', 'EV70R')));
    });

    test('回歸：純可見光率的 word 仍整個移除', () {
      expect(tk('MOT40 40% >40 >70%'), isEmpty);
      // >4OX 是 >40% 的誤讀，尾綴剝不乾淨時不可殘留成 token
      expect(tk('Derno CMSO+ >4OX >402'), containsAll(['DENO', 'CMSO']));
      expect(tk('Derno CMSO+ >4OX >402'), hasLength(2));
    });
  });

  group('純數字 token 降權（可見光率不該搶型號的權重）', () {
    test('SUNMARK XS45 40 UP → XS45 分數高於 XR40', () {
      final parsed = LabelTextParser.parse('SUNMARK XS45 40 UP');
      expect(parsed.scoreProduct('SUNMARK', 'XS45'),
          greaterThan(parsed.scoreProduct('SUNMARK', 'XR40')));
      expect(parsed.scoreProduct('SUNMARK', 'XR40'), lessThan(0.5));
    });

    test('YUEACHING SY88 70+ → 不可誤判為達豐 XT70', () {
      final parsed = LabelTextParser.parse('YUEACHING SY88 70+');
      expect(parsed.scoreProduct('達豐', 'XT70'), lessThan(0.5));
    });

    test('回歸：型號本身是純數字時仍要命中（FSK 5080(K)）', () {
      final parsed = LabelTextParser.parse('FSK 5080(K) VLT>40');
      expect(parsed.scoreProduct('FSK', '5080(K)'), greaterThanOrEqualTo(0.5));
    });
  });

  group('型號 token 重複廠牌前綴', () {
    test('JTN-AR75 → 額外保留 AR75 並對上「全能系列AR-7595」', () {
      final parsed = LabelTextParser.parse('JTN JTN-AR75');
      expect(parsed.tokens, contains('AR75'));
      expect(parsed.scoreProduct('JTN', '全能系列AR-7595'),
          greaterThanOrEqualTo(0.5));
      expect(parsed.scoreProduct('JTN', '鈦金系列TG-4398'), lessThan(0.5));
    });
  });

  group('標貼只印「廠牌前綴-型號」一串（JTN-CC80）', () {
    test('單一 token 也要對上「晶透系列CC-8090」', () {
      final parsed = LabelTextParser.parse('JTN-CC80');
      expect(parsed.tokens, equals(['JTN-CC80']));
      expect(parsed.scoreProduct('JTN', '晶透系列CC-8090'),
          greaterThanOrEqualTo(0.5));
    });

    test('尾段只比型號，不可讓同廠牌其他款全部命中', () {
      final parsed = LabelTextParser.parse('JTN-CC80');
      expect(parsed.scoreProduct('JTN', '鈦金系列TG-4398'), lessThan(0.5));
      expect(parsed.scoreProduct('JTN', '璀璨系列BSX70'), lessThan(0.5));
      expect(parsed.scoreProduct('JTN', '晶透系列CC-4590'), lessThan(0.5));
    });

    test('其餘 JTN 系列都要對上', () {
      expect(LabelTextParser.parse('JTN-TG43').scoreProduct('JTN', '鈦金系列TG-4398'),
          greaterThanOrEqualTo(0.5));
      expect(LabelTextParser.parse('JTN-RG50').scoreProduct('JTN', '稀金系列RG-5095'),
          greaterThanOrEqualTo(0.5));
      expect(LabelTextParser.parse('JTN-UT70').scoreProduct('JTN', '極致系列UT-7098'),
          greaterThanOrEqualTo(0.5));
    });

    test('回歸：尾段是純數字時不觸發（MTT5-50 不可命中 MT75-80）', () {
      final parsed = LabelTextParser.parse('DernMTT5-50 >40');
      expect(parsed.scoreProduct('DENO 丹龍', 'MT75-80'), lessThan(0.5));
      expect(parsed.scoreProduct('DENO 丹龍', 'MT75-50'),
          greaterThanOrEqualTo(0.5));
    });
  });

  group('OCR 讀不出的字元當萬用字元（AR?5）', () {
    test('AR?5 保留萬用字元樣式，不是單純刪字', () {
      final parsed = LabelTextParser.parse('JTN AR?5');
      expect(parsed.tokens, containsAll(['JTN', 'AR5']));
      expect(parsed.tokenPatterns['AR5'], 'AR.?5');
    });

    test('對上「全能系列AR-7595」且分數高於 SUNMARK STAR55', () {
      final parsed = LabelTextParser.parse('JTN AR?5');
      final jtn = parsed.scoreProduct('JTN', '全能系列AR-7595');
      final sunmark = parsed.scoreProduct('SUNMARK', 'STAR55');
      expect(jtn, greaterThanOrEqualTo(0.5));
      expect(jtn, greaterThan(sunmark));
    });

    test('黏成一串的 JTN-AR?5 也要對上', () {
      final parsed = LabelTextParser.parse('JTN-AR?5');
      expect(parsed.scoreProduct('JTN', '全能系列AR-7595'),
          greaterThanOrEqualTo(0.5));
    });

    test('回歸：沒有字元被清掉時不產生樣式', () {
      expect(LabelTextParser.parse('JTN-CC80').tokenPatterns, isEmpty);
    });

    test('回歸：CM50+ 的 + 被清掉也不影響命中', () {
      final parsed = LabelTextParser.parse('Derno CMSO+ >4OX >402');
      expect(parsed.scoreProduct('DENO 丹龍', 'CM50+'),
          greaterThanOrEqualTo(0.5));
    });
  });

  group('DEN 前綴切分與中文幻覺降權（DenSSR40M >40 星新得）', () {
    const raw = 'DenSSR40M >40 星新得';

    test('Den 黏住型號時也要切開', () {
      expect(tk(raw), containsAll(['DENO', 'SSR40M']));
    });

    test('OCR 幻覺出的中文不可搶走型號權重', () {
      final parsed = LabelTextParser.parse(raw);
      expect(parsed.tokens, contains('星新得'));
      expect(parsed.scoreProduct('DENO 丹龍', 'SSR40M'),
          greaterThanOrEqualTo(0.5));
    });

    test('沒有雜訊中文時同樣命中', () {
      expect(LabelTextParser.parse('DenSSR40M >40')
          .scoreProduct('DENO 丹龍', 'SSR40M'), greaterThanOrEqualTo(0.5));
    });

    test('回歸：DENO 單獨一個 token 不可被切', () {
      expect(tk('Deno CM50+ >40%'), contains('DENO'));
      expect(tk('Deno CM50+ >40%'), isNot(contains('O')));
    });

    test('回歸：中文型號前綴仍可命中（菁英 GH70）', () {
      final parsed = LabelTextParser.parse('Deno SUPER-菁英 GH70 >70%');
      expect(parsed.scoreProduct('DENO 丹龍', '菁英 GH70'),
          greaterThanOrEqualTo(0.5));
    });
  });

  group('DENO SUPER-LEX（DenoSUPER-LEX GE-70 >70Z）', () {
    const raw = 'DenoSUPER-LEX GE-70 >70Z';

    test('DENO 前綴切開，型號 token 保留', () {
      expect(tk(raw), containsAll(['DENO', 'SUPER-LEX', 'GE-70']));
    });

    test('分數要高於 Orange film Orange-70', () {
      final parsed = LabelTextParser.parse(raw);
      final deno = parsed.scoreProduct('DENO 丹龍', '菁英 GE70');
      expect(deno, greaterThanOrEqualTo(0.5));
      expect(deno, greaterThan(parsed.scoreProduct('Orange film', 'Orange-70')));
    });

    test('回歸：>70Z（% 誤讀為 Z）仍視為可見光率並移除', () {
      expect(tk(raw), isNot(contains('70Z')));
    });
  });

  group('V-KOOL PG45（連字號消失 + 4 讀成 A）', () {
    const raw = 'VKOOL PGA5 VLT. 40.7%';

    test('VLT 與可見光率都被濾掉', () {
      expect(tk(raw), equals(['VKOOL', 'PGA5']));
    });

    test('PGA5 經 A↔4 容錯可對上 PG45', () {
      final parsed = LabelTextParser.parse(raw);
      expect(parsed.scoreProduct('V-KOOL', 'PG45'), greaterThanOrEqualTo(0.5));
    });

    test('有廠牌字的 V-KOOL 應高於同型號的 SUNMARK PG45', () {
      final parsed = LabelTextParser.parse(raw);
      expect(parsed.scoreProduct('V-KOOL', 'PG45'),
          greaterThan(parsed.scoreProduct('SUNMARK', 'PG45')));
    });

    test('回歸：A↔4 不可讓不相干型號達門檻', () {
      final parsed = LabelTextParser.parse(raw);
      expect(parsed.scoreProduct('V-KOOL', 'PG72'), lessThan(0.5));
      expect(parsed.scoreProduct('POLAR', 'PA40'), lessThan(0.5));
    });
  });

  group('V-KOOL UXM70（7 讀成 Z、0 讀成 O、VLT 讀成 VLL）', () {
    const raw = 'AKOOL UXMZO VLL 76.0%';

    test('VLL 視為 VLT 誤讀並濾掉', () {
      expect(tk(raw), equals(['AKOOL', 'UXMZO']));
    });

    test('UXMZO 可對上 UXM70（7↔Z 與 0↔O 同時成立）', () {
      expect(LabelTextParser.parse(raw).scoreProduct('V-KOOL', 'UXM70'),
          greaterThanOrEqualTo(0.5));
    });

    test('形近字是「圖」不是「分組」：T 與 Z 不可互通', () {
      // 7 像 T 也像 Z，但 MT70 不該被讀成 MZ70 的標貼命中
      final parsed = LabelTextParser.parse('MZ70');
      expect(parsed.scoreProduct('X', 'MT70'), lessThan(0.5));
    });

    test('回歸：UXMZO 不可命中 V-KOOL 其他型號', () {
      final parsed = LabelTextParser.parse(raw);
      expect(parsed.scoreProduct('V-KOOL', 'UXM40'), lessThan(0.5));
      expect(parsed.scoreProduct('V-KOOL', 'PG70+'), lessThan(0.5));
    });
  });

  group('VLT 標籤誤讀：用位置判斷而非逐一加忽略字串', () {
    test('UXMZO VEL 76.0% → VEL 降權，型號仍可命中', () {
      final parsed = LabelTextParser.parse('UXMZO VEL 76.0%');
      expect(parsed.tokens, equals(['UXMZO', 'VEL']));
      expect(parsed.lowPriorityTokens, contains('VEL'));
      expect(parsed.scoreProduct('V-KOOL', 'UXM70'), greaterThanOrEqualTo(0.5));
    });

    test('沒見過的誤讀形狀（VIT）也一樣處理', () {
      final parsed = LabelTextParser.parse('UXM70 VIT 76.0%');
      expect(parsed.lowPriorityTokens, contains('VIT'));
      expect(parsed.scoreProduct('V-KOOL', 'UXM70'), greaterThanOrEqualTo(0.5));
    });

    test('回歸：前一個字已被忽略字串丟掉時，不可再往前誤傷型號', () {
      final parsed = LabelTextParser.parse('AKOOL UXMZO VLL 76.0%');
      expect(parsed.lowPriorityTokens, isNot(contains('UXMZO')));
      expect(parsed.scoreProduct('V-KOOL', 'UXM70'), greaterThanOrEqualTo(0.5));
    });

    test('回歸：GS70 PLUS 70% 的 PLUS 降權但仍算分', () {
      final parsed = LabelTextParser.parse('GREENWAY GS70 PLUS 70%');
      expect(parsed.lowPriorityTokens, contains('PLUS'));
      expect(parsed.scoreProduct('GREENWAY FILM 格菱威隔熱紙', 'GS70 PLUS'),
          greaterThanOrEqualTo(0.5));
    });
  });

  group('既有行為回歸', () {
    test('觸發字串移除：MOT40 40% → 空', () {
      expect(tk('MOT40 40%'), isEmpty);
    });
    test('保留型號內連字號：AI-40', () {
      expect(tk('AI-40'), contains('AI-40'));
    });
  });
}
