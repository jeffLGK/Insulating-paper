/// 從 OCR 原始文字中解析隔熱紙標貼的結構化資訊。
///
/// 典型標貼文字範例：
///   "V-KOOL\nUXM70"
///   "3M\nCS35"
///   "Johnson\nJW50"
///   "AI-40"       → tokens: ['AI-40']
///   "MOT40"       → 整個 token 含 MOT → 全部移除 → nothing
///   "40%"         → 整個 token 含 %   → 全部移除 → nothing
///   ">40"         → 整個 token 含 >   → 全部移除 → nothing
class LabelTextParser {
  // ── 觸發字串（合併）：含有以下任一字串的 token 整個移除 ──────────
  //
  // 規則：token.contains(trigger) → 整個 token 移除
  // 例：MOT40 含 MOT → 全部移除；40% 含 % → 全部移除
  // 'UP' 使用精確相等比對，避免誤刪含 UP 的型號（如 SUPER、SETUP）
  static const _triggers = [
    '>',
    '%',
    'MOT', 'GBS', 'GRA', 'GMK', 'AAK', 'AAP',
    'ACT', 'AEV', 'AKP', 'AVN', 'AVK', 'AUV', 'ATK',
    'MIN', 'VLT', 'USA', 'ALV', 'AUL', 'AGC', 'AUH',
    // >>> RULE_BUILDER_TRIGGERS
    'WINDOW',
    'FILMS',
    'VLL', // VLT 被 OCR 讀成 VLL（V-KOOL UXM70 實機案例）
    // <<< RULE_BUILDER_TRIGGERS
  ];

  // ── OCR 誤讀／品牌正規化對應（前處理階段套用 replaceAll） ─────────
  //
  // 規則：text.replaceAll(key, value)，在分割 token 前先把 OCR 常見誤讀字串
  // 修正成正確品牌字。例：'CPX' → 'CLEARPLEX'（normalize 後可匹配 'Clear Plex'）。
  //
  // 取代值可以含空白（取代發生在分割 token 之前），用來把 OCR 黏在一起的
  // 「廠牌+型號」切開，例：'DERNMTT5-50' → 'DENO MTT5-50'。
  // 注意：套用順序 = 宣告順序，長的 key 必須排在短 key 前面
  //      （'DERNO' 要先於 'DERN'，否則 'DERNO' 會被切成 'DENO O'）。
  static const _ocrReplacements = <String, String>{
    'CPX': 'CLEARPLEX',
    // >>> RULE_BUILDER_REPLACEMENTS
    '550': 'S50',
    'G570': 'GS70',
    'DERNO': 'DENO',
    'DERN': 'DENO ',
    // <<< RULE_BUILDER_REPLACEMENTS
  };

  // token 可保留的字元（其餘視為 OCR 讀不出，改記成萬用字元）
  static final _patternKeep = RegExp(r'[A-Z0-9\-一-鿿㐀-䶿]');

  // 整個 word 就是可見光率：76.0%、>40、40% …（用於步驟 4c 鄰接判斷）
  static final _pureRateWord = RegExp(r'^[-\s]*[<>]?\s*\d+(?:\.\d+)?\s*%?$');
  // 2~4 個字母的短字（VLT/VLL/VEL 這類標籤字）
  static final _shortAlphaWord = RegExp(r'^[A-Z]{2,4}$');

  // 可見光率尾綴：-50%、>40%、>40、-75.1% …（用於步驟 4a 剝除）
  static final _vltSuffix = RegExp(r'[-\s]*[<>]?\s*\d+(?:\.\d+)?\s*%?$');

  /// 依 OCR 文字中出現的品牌關鍵字，套用該品牌的「文字層級」特殊前處理。
  static String _applyBrandSpecialRules(String text) {
    // COSMI（可舒您）：OCR 常把型號中的 '-' 誤讀成 '_'，還原回來
    if (text.contains('COSMI') || text.contains('可舒您')) {
      text = text.replaceAll('_', '-');
    }
    return text;
  }

  // ── CAROYAL 系列裸數字補字母前綴（token 層級查表，對應不規則） ──
  // key = '系列詞_數字'（VLT/% 已在前面移除，故系列詞與數字相鄰）。
  static const _caroyalTokenMap = <String, String>{
    'RSUPREME_70': 'RS7', 'RSUPREME_40': 'RS4',
    'SUPREME_70': 'SUPREME S7', 'SUPREME_45': 'SUPREME S5',
    'PURITY_75': 'PURITY P75', 'PURITY_45': 'PURITY P45',
    'ROYAL_75': 'ROYAL R75', 'ROYAL_45': 'ROYAL R45',
    'GLORY_70': 'GLORY G70', 'GLORY_55': 'GLORY G55', 'GLORY_45': 'GLORY G45',
    'CAT_70': 'CAT70',
  };

  /// token 開頭黏著的 DENO 廠牌前綴長度；沒有可切的前綴時回傳 0。
  static int _denoPrefixLen(String token) {
    if (token.startsWith('DENO')) return token.length > 4 ? 4 : 0;
    if (token.startsWith('DEN')) return token.length > 3 ? 3 : 0;
    return 0;
  }

  /// 依 OCR 文字中出現的品牌關鍵字，套用該品牌的「token 層級」特殊規則。
  static List<String> _applyBrandTokenRules(List<String> tokens, String rawUpper) {
    // CAROYAL：把相鄰的「系列詞 + 裸數字」依查表轉成型號代碼
    if (rawUpper.contains('CAROYAL')) {
      final out = <String>[];
      for (int i = 0; i < tokens.length; i++) {
        if (i + 1 < tokens.length) {
          final mapped = _caroyalTokenMap['${tokens[i]}_${tokens[i + 1]}'];
          if (mapped != null) {
            out.addAll(mapped.split(' '));
            i++; // 跳過已消化的數字 token
            continue;
          }
        }
        out.add(tokens[i]);
      }
      tokens = out;
    }
    // KORAAN：移除尾端獨立的可見光數字 token（如 KN-N70 之後的 70/40）
    if (rawUpper.contains('KORAAN')) {
      while (tokens.isNotEmpty && RegExp(r'^\d+$').hasMatch(tokens.last)) {
        tokens.removeLast();
      }
    }

    // DENO（丹龍）：點陣字體常把廠牌與型號黏成一個 token，在此切開。
    //   DENOMT75-50 → DENO + MT75-50
    //   logo 的 'o' 讀不出時：DENSSR40M → DENO + SSR40M
    // 全部認證產品中 DEN 開頭的廠牌只有 DENO 一家，故此前綴切分不會誤傷別人。
    if (tokens.any((t) => _denoPrefixLen(t) > 0)) {
      final out = <String>[];
      for (final t in tokens) {
        final cut = _denoPrefixLen(t);
        if (cut > 0) {
          final rest = t.substring(cut).replaceAll(RegExp(r'^-+'), '');
          if (!out.contains('DENO')) out.add('DENO');
          if (rest.length >= 2 && !out.contains(rest)) out.add(rest);
        } else if (!out.contains(t)) {
          out.add(t);
        }
      }
      tokens = out;
    }

    // 型號 token 重複了廠牌前綴（標貼寫 JTN-AR75，資料庫登記為「全能系列AR-7595」）
    // → 額外保留去前綴版本，讓型號對得上。原 token 保留不動。
    final extra = <String>[];
    for (final token in tokens) {
      for (final prefix in tokens) {
        if (prefix == token || prefix.length < 2) continue;
        if (!token.startsWith(prefix)) continue;
        final rest =
            token.substring(prefix.length).replaceAll(RegExp(r'^-+'), '');
        if (rest.length >= 2 &&
            RegExp(r'[A-Z]').hasMatch(rest) &&
            !tokens.contains(rest) &&
            !extra.contains(rest)) {
          extra.add(rest);
        }
      }
    }
    return extra.isEmpty ? tokens : [...tokens, ...extra];
  }

  // ── 公開方法 ────────────────────────────────────────────────────

  /// 保留連字符版本：以空白與斜線為分隔符拆成 token 列表（保留 `-`）。
  /// 用於優先搜尋含 `-` 的資料庫比對。
  static List<String> likeTokensWithHyphens(String rawText) {
    return rawText
        .trim()
        .toUpperCase()
        .split(RegExp(r'[\s\/]+'))
        .where((t) => t.isNotEmpty)
        .toList();
  }

  /// 將 OCR 原始文字以空白、斜線與「-」為分隔符拆成 token 列表。
  static List<String> likeTokens(String rawText) {
    return rawText
        .trim()
        .toUpperCase()
        .split(RegExp(r'[\s\/\-]+'))
        .where((t) => t.isNotEmpty)
        .toList();
  }

  /// 解析 OCR 文字，回傳 [ParsedLabel]。
  ///
  /// 前處理順序：
  ///   1. 轉大寫
  ///   2. CPX → CLEARPLEX（品牌對應，normalize 後可匹配資料庫 'Clear Plex'）
  ///   3. 以空白、斜線分割成 words（保留 `-`）
  ///   4. 逐 word 檢查：含任一觸發字串 → 整個 word 移除
  ///      UP → 僅整詞相等才移除
  ///   5. 清理殘留非英數/連字符字元，修剪頭尾連字符，長度 < 2 的丟棄
  ///   6. 去除重複數字 token
  static ParsedLabel parse(String rawText) {
    if (rawText.trim().isEmpty) {
      return ParsedLabel(tokens: [], rawText: rawText);
    }

    // ── 步驟 1：轉大寫 ────────────────────────────────────────────
    String text = rawText.toUpperCase();

    // ── 步驟 2a：廠牌條件式特殊規則（COSMI/CAROYAL，依 OCR 內品牌字觸發） ──
    text = _applyBrandSpecialRules(text);

    // ── 步驟 2b：OCR 誤讀／品牌對應（如 CPX → CLEARPLEX） ─────────
    // 以「token 起始邊界」套用（前一字非英數才取代），避免 550→S50
    // 誤傷 FSK BW550（550 為字尾不取代）。注意：對應 key 僅限英數/中文。
    _ocrReplacements.forEach((from, to) {
      text = text.replaceAllMapped(RegExp('(?<![A-Z0-9])$from'), (_) => to);
    });

    // ── 步驟 3：分割成 words（以空白、斜線為分隔符，保留 `-`） ───
    final words = text
        .split(RegExp(r'[\s\/]+'))
        .where((w) => w.isNotEmpty)
        .toList();

    // ── 步驟 4：逐 word 過濾 ──────────────────────────────────────
    final kept = <String>[];
    // 與 words 等長：該位置保留下來的字串，被丟掉則為 null（供步驟 4c 判斷鄰接）
    final keptPerWord = <String?>[];
    for (final word in words) {
      bool discard = false;

      // 4a. 可見光率尾綴：OCR 常把型號與可見光率黏成一個 word
      //     （ES50-50%、FS-70M-75.1%、EV70-70%）。此時只剝掉尾綴保留型號，
      //     不要整個 word 丟掉。純粹是可見光率的 word（40%、>40）尾綴從
      //     開頭就吃光，start == 0，仍交給下面的觸發字串規則整個移除。
      if ((word.contains('%') || word.contains('>')) &&
          !_triggers.any((t) => t.length > 1 && word.contains(t))) {
        final m = _vltSuffix.firstMatch(word);
        if (m != null && m.start > 0) {
          final head = word
              .substring(0, m.start)
              .replaceAll(RegExp(r'[^A-Z0-9\-一-鿿㐀-䶿]'), '')
              .replaceAll(RegExp(r'^-+|-+$'), '');
          if (head.length >= 2 && RegExp(r'[A-Z]').hasMatch(head)) {
            kept.add(head);
            keptPerWord.add(head);
            continue;
          }
        }
      }

      // 觸發字串：含有 → 整個 word 移除
      for (final trigger in _triggers) {
        if (word.contains(trigger)) {
          discard = true;
          break;
        }
      }

      // 'UP' 特殊處理：整詞相等才移除，避免誤刪 SUPER、SETUP 等型號
      if (!discard && word == 'UP') {
        discard = true;
      }

      if (!discard) kept.add(word);
      keptPerWord.add(discard ? null : word);
    }

    // ── 步驟 4c：緊鄰「純可見光率」的短字母 token 降權 ───────────
    //
    // 標貼上可見光率前面那個字幾乎都是 VLT 標籤，而 OCR 每次讀錯的樣子都不同
    // （VLT→VLL→VEL…），逐一加進忽略字串是打地鼠。改用位置判斷：
    // 被整個丟掉的「純可見光率」word，其前一個 word 若是 2~4 個字母的短字，
    // 就降到最低權重——不是丟掉，萬一它其實是型號的一部分仍算分。
    // 注意：前一個 word 本身已被丟掉時（VLL 已在忽略字串內）不再往前找，
    // 否則會誤傷真正的型號。
    final lowPriority = <String>{};
    for (int i = 1; i < words.length; i++) {
      if (keptPerWord[i] != null || !_pureRateWord.hasMatch(words[i])) continue;
      final prev = keptPerWord[i - 1];
      if (prev != null && _shortAlphaWord.hasMatch(prev)) lowPriority.add(prev);
    }

    // ── 步驟 5 & 6：清理並建立最終 tokens ────────────────────────
    final tokens = <String>[];
    final seenNums = <String>{}; // 去除重複數字
    final patterns = <String, String>{}; // token → 含萬用字元的樣式

    for (final word in kept) {
      // 保留英數字、連字符與繁體中文字元，清理其他特殊字元
      final clean = word
          .replaceAll(RegExp(r'[^A-Z0-9\-\u4E00-\u9FFF\u3400-\u4DBF]'), '')
          .replaceAll(RegExp(r'^-+|-+$'), ''); // 修剪頭尾連字符
      if (clean.length < 2) continue;

      // 純數字 token 去重
      final isPureNum = RegExp(r'^\d+\.?\d*$').hasMatch(clean);
      if (isPureNum) {
        if (!seenNums.add(clean)) continue;
      }

      // 被清掉的字元改記成萬用字元，避免「刪字」生出別的型號
      // （AR?5 直接刪掉 '?' 會變成 AR5，剛好是 SUNMARK STAR55 的子字串）
      final pattern = _buildWildcardPattern(word);
      if (pattern != null) patterns.putIfAbsent(clean, () => pattern);

      if (!tokens.contains(clean)) tokens.add(clean);
    }

    // ── 步驟 7：廠牌條件式 token 規則（CAROYAL 補前綴、KORAAN 去尾數） ──
    final finalTokens = _applyBrandTokenRules(tokens, rawText.toUpperCase());

    return ParsedLabel(
      tokens: finalTokens,
      rawText: rawText,
      tokenPatterns: patterns,
      lowPriorityTokens: lowPriority,
    );
  }

  /// 把 OCR 讀不出而被清掉的字元換成萬用字元 `.?`，回傳可當 RegExp 用的樣式。
  /// 完全沒有字元被清掉時回傳 null（代表不需要走萬用字元比對）。
  ///
  /// 例：'AR?5'  → 'AR.?5'（可對上「全能系列AR-7595」的 AR75）
  ///     'CM50+' → 'CM50.?'（`.?` 可有可無，仍對得上 CM50）
  static String? _buildWildcardPattern(String word) {
    final buf = StringBuffer();
    for (final ch in word.split('')) {
      buf.write(_patternKeep.hasMatch(ch) ? ch : '.?');
    }
    final pattern = buf.toString().replaceAll(RegExp(r'^-+|-+$'), '');
    return pattern.contains('.?') ? pattern : null;
  }
}

// ── 資料類別 ────────────────────────────────────────────────────────

class ParsedLabel {
  final List<String> tokens;
  final String rawText;

  /// token → 含萬用字元 `.?` 的樣式，只有「OCR 有字元讀不出來」的 token 才有。
  /// 例：OCR 讀到 'AR?5' → tokens 收 'AR5'，這裡收 'AR5' → 'AR.?5'。
  final Map<String, String> tokenPatterns;

  /// 緊鄰可見光率、疑似 VLT 標籤誤讀的 token（VLL、VEL…），領最低權重。
  final Set<String> lowPriorityTokens;

  const ParsedLabel({
    required this.tokens,
    required this.rawText,
    this.tokenPatterns = const {},
    this.lowPriorityTokens = const {},
  });

  /// OCR 有擷取到有效內容
  bool get hasContent => tokens.isNotEmpty;

  /// 是否辨識到 SA\d+ 或 FA\d+ 格式的 token（專業機構印製序號）
  bool get isProfessionalSerialFormat {
    final pattern = RegExp(r'^(SA|FA)\d+$', caseSensitive: false);
    return tokens.any((t) => pattern.hasMatch(t));
  }

  /// 品牌/型號 token 數量
  int get tokenCount => tokens.length;

  /// 去除所有非英數字與非中文字符號，用於寬鬆比對。
  /// 例："V-KOOL" → "VKOOL"、"3M" → "3M"、"威固" → "威固"
  static String _normalize(String s) =>
      s.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9\u4E00-\u9FFF\u3400-\u4DBF]'), '');

  /// 形近字歸一化：把 OCR 容易互相誤讀的字母／數字折合成同一個字元。
  ///
  /// 形近字對照表：key 的字元可能被 OCR 讀成 value 裡的任一字元。
  ///
  /// 這是「圖」而不是「分組」——7 像 T 也像 Z，但 T 和 Z 彼此不像。
  /// 早期版本把形近字折合成同一個字元（O→0、Z→2、T→7），
  /// 那種做法表達不出這種關係：`UXM70` 被讀成 `UXMZO` 時，
  /// Z 折成 2、7 維持 7，兩邊永遠碰不到面。
  ///
  /// 實機案例：CM50→CMSO、MT75→MTT5、PG45→PGA5、UXM70→UXMZO。
  /// 僅用於 scoreProduct 的容錯比對，不影響 tokens 本身。
  static const _confusables = <String, String>{
    '0': 'O', 'O': '0',
    '1': 'IL', 'I': '1L', 'L': '1I',
    '2': 'Z', 'Z': '27',
    '5': 'S', 'S': '5',
    '6': 'G', 'G': '6',
    '7': 'TZ', 'T': '7',
    '8': 'B', 'B': '8',
    '4': 'A', 'A': '4',
  };

  static bool _charsAlike(String a, String b) =>
      a == b || (_confusables[a]?.contains(b) ?? false);

  /// [haystack] 裡是否存在與 [needle]「逐字形近相符」的片段（長度相同）。
  static bool _confusableContains(String haystack, String needle) {
    if (needle.isEmpty || needle.length > haystack.length) return false;
    for (int start = 0; start + needle.length <= haystack.length; start++) {
      var ok = true;
      for (int i = 0; i < needle.length; i++) {
        if (!_charsAlike(haystack[start + i], needle[i])) {
          ok = false;
          break;
        }
      }
      if (ok) return true;
    }
    return false;
  }

  /// 同 [_containsEnough]，但允許形近字。
  static bool _containsEnoughAlike(String token, String other) {
    if (other.isEmpty || other.length < _minCoverage * token.length) {
      return false;
    }
    return _confusableContains(token, other);
  }

  /// 「token 包含了品牌／型號」方向要求的最低覆蓋率。
  ///
  /// 沒有這道護欄時，OCR 黏成一團的長 token（如 "DERNMTT5-50"）只要內含
  /// 某個短型號（GREENWAY 的 "S50" 折合後為 "550"）就會被判定命中並拿滿分。
  /// 要求被包含的字串至少佔 token 的七成，才算真的對上。
  /// （0.6 時 "MTT5-50" 仍會吃到 KDX 的 "TS 50"；0.7 可濾掉而不影響命中率）
  static const _minCoverage = 0.7;

  static bool _containsEnough(String token, String other) {
    if (other.isEmpty || !token.contains(other)) return false;
    return other.length >= _minCoverage * token.length;
  }

  static final _pureNumToken = RegExp(r'^\d+\.?\d*$');
  static final _cjkOnlyToken = RegExp(r'^[一-鿿㐀-䶿]+$');

  /// 依 token 位置（由右往前）計算比對權重。
  ///
  ///   1 個 token：[1.00]
  ///   2 個 token：[0.35, 0.65]          ← 左→右
  ///   3 個 token：[0.10, 0.30, 0.60]
  ///   4+ tokens ：最右=0.60、次右=0.30，
  ///               其餘 (count-2) 個 token 平均共享 0.10
  ///
  /// 例外：以下兩種 token 一律排到最低權重欄位
  ///   - 純數字（"70"、"40"）：幾乎都是可見光率而非型號，
  ///     避免標貼上的 40 讓資料庫裡任何 XX40 拿到 0.60。
  ///   - 純中文（"星新得"）：ML Kit 中文模型偶爾會從點陣網點幻覺出中文字，
  ///     這種雜訊若落在最右邊會搶走型號應得的 0.60。
  ///   - [lowPriority]：緊鄰可見光率的短字母 token（VLT 標籤誤讀成 VLL、VEL…）
  static List<double> _buildWeights(
      List<String> tokens, Set<String> lowPriority) {
    final count = tokens.length;
    if (count == 0) return [];

    final List<double> base;
    if (count == 1) {
      base = [1.0];
    } else if (count == 2) {
      base = [0.35, 0.65];
    } else {
      final restCount = count - 2;
      final eachRest = 0.10 / restCount;
      base = [...List.filled(restCount, eachRest), 0.30, 0.60];
    }

    // 排序：降權 token 先（領最低的權重欄位），其餘維持原本由左至右順序
    bool demoted(String t) =>
        _pureNumToken.hasMatch(t) ||
        _cjkOnlyToken.hasMatch(t) ||
        lowPriority.contains(t);

    final order = List<int>.generate(count, (i) => i)
      ..sort((a, b) {
        final na = demoted(tokens[a]) ? 0 : 1;
        final nb = demoted(tokens[b]) ? 0 : 1;
        return na != nb ? na - nb : a - b;
      });

    final out = List<double>.filled(count, 0.0);
    for (int slot = 0; slot < count; slot++) {
      out[order[slot]] = base[slot];
    }
    return out;
  }

  /// 對每個資料庫產品計算 OCR 匹配分數（0.0 ~ 1.0）。
  ///
  /// 比對策略（依序嘗試）：
  ///   ① 正規化後 contains 比對
  ///   ② token 較長，包含了品牌或型號（應對 OCR 多餘字元）
  ///   ③ 形近字容錯（O↔0、S↔5、I↔1、Z↔2、B↔8、T↔7）
  ///   ④ OCR 讀不出的字元當萬用字元（AR?5 → AR.?5）
  ///   ⑤ 連字號 token 的最後一段，只對型號再比一次（JTN-CC80 → CC80）
  ///
  /// 比對權重（由右往左）：
  ///   rightmost = 60%（2 tokens 時為 65%）
  ///   second    = 30%（2 tokens 時為 35%）
  ///   rest      = 10% 平均分配
  ///
  /// 分數 = Σ(命中 token 之權重)，上限 1.0
  double scoreProduct(String brand, String model) {
    if (tokens.isEmpty) return 0.0;

    final normBrand = _normalize(brand);
    final normModel = _normalize(model);
    final weights = _buildWeights(tokens, lowPriorityTokens);

    double totalScore = 0.0;

    for (int i = 0; i < tokens.length; i++) {
      final normToken = _normalize(tokens[i]);
      if (normToken.isEmpty) continue;

      bool hit = false;

      // ① 正規化後 contains 比對（主要路徑）
      if (normBrand.contains(normToken) || normModel.contains(normToken)) {
        hit = true;
      }
      // ② token 較長，包含了品牌或型號（應對 OCR 多餘字元）
      // 需通過覆蓋率護欄，避免黏成一團的長 token 內含短型號就算命中
      else if (_containsEnough(normToken, normBrand) ||
          _containsEnough(normToken, normModel)) {
        hit = true;
      }
      // ③ 容錯：逐字形近比對（0↔O、5↔S、1↔I/L、2↔Z、7↔T/Z、8↔B、4↔A、6↔G）
      else {
        if (_confusableContains(normBrand, normToken) ||
            _confusableContains(normModel, normToken) ||
            _containsEnoughAlike(normToken, normBrand) ||
            _containsEnoughAlike(normToken, normModel)) {
          hit = true;
        }
      }

      // ④ OCR 讀不出的字元當萬用字元再比一次
      //    （'AR?5' → 'AR.?5'，可對上「全能系列AR-7595」的 AR75）
      final pattern = tokenPatterns[tokens[i]];
      if (!hit && pattern != null) {
        final re = RegExp(pattern.replaceAll('-', ''));
        hit = re.hasMatch(normBrand) || re.hasMatch(normModel);
      }

      // ⑤ 連字號 token 的最後一段，另外只對「型號」比一次
      //
      // 標貼印 JTN-CC80（廠牌前綴黏在型號前），資料庫登記為「晶透系列CC-8090」。
      // 刻意不比對廠牌：否則 JTN-CC80 的 'JTN' 會讓該廠牌每一款都命中。
      // 尾段需含字母且至少 3 字，故 MT75-50 的 '50' 不會觸發。
      if (!hit && tokens[i].contains('-')) {
        final tail = _normalize(tokens[i].split('-').last);
        if (tail.length >= 3 && RegExp(r'[A-Z]').hasMatch(tail)) {
          hit = normModel.contains(tail) ||
              _confusableContains(normModel, tail);
          if (!hit && pattern != null && pattern.contains('-')) {
            hit = RegExp(pattern.split('-').last).hasMatch(normModel);
          }
        }
      }

      if (hit) totalScore += weights[i];
    }

    return totalScore.clamp(0.0, 1.0);
  }

  @override
  String toString() => 'ParsedLabel(tokens=$tokens)';
}
