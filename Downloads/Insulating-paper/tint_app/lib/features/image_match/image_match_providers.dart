import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/image/similarity_calculator.dart';
import '../../core/ocr/label_text_parser.dart';
import '../../core/ocr/ocr_service.dart';
import '../../data/models/tint_product.dart';

export '../../core/image/similarity_calculator.dart' show MatchResult, MatchSource;

// ── 狀態定義 ────────────────────────────────────────────────────

enum MatchStatus { idle, loading, done, noMatch, error, professionalLabel }

class ImageMatchState {
  final MatchStatus status;
  final List<MatchResult> results;
  final Uint8List? queryBytes;
  final String? errorMessage;

  /// 目前進行中的步驟描述（顯示於 loading 畫面）
  final String progressMessage;

  /// OCR 辨識出的原始文字（僅供顯示除錯用）
  final String? ocrRawText;

  /// OCR 辨識到 SA\d+ 或 FA\d+ 格式（專業機構印製序號）
  final bool isProfessionalLabel;

  const ImageMatchState({
    this.status = MatchStatus.idle,
    this.results = const [],
    this.queryBytes,
    this.errorMessage,
    this.progressMessage = '',
    this.ocrRawText,
    this.isProfessionalLabel = false,
  });

  ImageMatchState copyWith({
    MatchStatus? status,
    List<MatchResult>? results,
    Uint8List? queryBytes,
    String? errorMessage,
    String? progressMessage,
    String? ocrRawText,
    bool? isProfessionalLabel,
  }) =>
      ImageMatchState(
        status: status ?? this.status,
        results: results ?? this.results,
        queryBytes: queryBytes ?? this.queryBytes,
        errorMessage: errorMessage ?? this.errorMessage,
        progressMessage: progressMessage ?? this.progressMessage,
        ocrRawText: ocrRawText ?? this.ocrRawText,
        isProfessionalLabel: isProfessionalLabel ?? this.isProfessionalLabel,
      );
}

// ── Notifier ────────────────────────────────────────────────────

class ImageMatchNotifier extends StateNotifier<ImageMatchState> {
  ImageMatchNotifier() : super(const ImageMatchState());

  Future<void> startMatch(Uint8List imageBytes) async {
    state = ImageMatchState(
      status: MatchStatus.loading,
      queryBytes: imageBytes,
      progressMessage: 'OCR 文字辨識中…',
    );

    try {
      // ══════════════════════════════════════════════════════════
      // Phase 1：OCR 文字辨識（主要方法）
      // ══════════════════════════════════════════════════════════
      final ocrText = await OcrService.extractText(imageBytes);
      final parsed = LabelTextParser.parse(ocrText);

      // ── 專業機構印製序號（SA* / FA*）→ 直接中止，不執行任何比對 ──
      if (parsed.isProfessionalSerialFormat) {
        state = state.copyWith(
          status: MatchStatus.professionalLabel,
          isProfessionalLabel: true,
          ocrRawText: ocrText.isEmpty ? null : ocrText,
        );
        return;
      }

      // ── OCR 比對資料庫 ───────────────────────────────────────────
      if (parsed.hasContent) {
        _emitProgress('比對資料庫中（OCR）…');
        final ocrResults = await _matchByOcr(parsed, ocrText);
        if (ocrResults.isNotEmpty) {
          state = state.copyWith(
            status: MatchStatus.done,
            results: ocrResults,
            ocrRawText: ocrText,
            isProfessionalLabel: false,
          );
          return;
        }
      }

      // ── 無符合結果 ───────────────────────────────────────────────
      state = state.copyWith(
        status: MatchStatus.noMatch,
        errorMessage: '無符合資料',
        ocrRawText: ocrText.isEmpty ? null : ocrText,
        isProfessionalLabel: false,
      );
    } catch (e) {
      state = state.copyWith(
        status: MatchStatus.error,
        errorMessage: '比對過程發生錯誤：$e',
      );
    }
  }

  // ── OCR 資料庫搜尋 ─────────────────────────────────────────────

  Future<List<MatchResult>> _matchByOcr(
      ParsedLabel parsed, String ocrText) async {
    final db = AppDatabase.instance;

    // ── 候選搜尋策略 ─────────────────────────────────────────────
    //
    // 一律使用 parse() 後的 token：已套用 OCR 誤讀對應（如 DERNO→DENO）
    // 並濾掉可見光率等雜訊（>40%、VLT…），避免雜訊 token 讓 SQL 查不到資料。
    //
    // ① 含有 `-` 的 token 做整段比對（例："V-KOOL UXM70" → ['V-KOOL']）
    // ② 將 `-` 也當分隔符，拆成更細的 tokens 搜尋（['V', 'KOOL', 'UXM70']）
    // ①②取聯集，不可「①搜到東西就不做②」：
    //    "GE-70" 字面上是 "Orange-70" 的子字串，①會搜到 Orange film 而停住，
    //    真正的 DENO「菁英 GE70」（沒有連字號）就永遠進不了候選名單。
    // ③ parse() 若把所有 token 濾光，才退回 OCR 原始文字分割

    final candidates = <TintProduct>[];
    final seen = <String>{};
    void addAll(List<TintProduct> rows) {
      for (final p in rows) {
        if (seen.add('${p.brand}\u0000${p.model}\u0000${p.certNumber}')) {
          candidates.add(p);
        }
      }
    }

    final hyphenTokens = parsed.tokens.where((t) => t.contains('-')).toList();
    if (hyphenTokens.isNotEmpty) {
      addAll(await db.searchByLikeTokens(hyphenTokens));
    }

    final splitTokens = parsed.tokens
        .expand((t) => t.split('-'))
        .where((t) => t.isNotEmpty)
        .toList();
    if (splitTokens.isNotEmpty) {
      addAll(await db.searchByLikeTokens(splitTokens));
    }

    // 仍無候選 → 以 OCR 原始文字（未套用規則）再試一次
    if (candidates.isEmpty) {
      final rawTokens = LabelTextParser.likeTokens(ocrText);
      if (rawTokens.isEmpty) return [];
      addAll(await db.searchByLikeTokens(rawTokens));
    }

    // 最後手段 → 全部產品拿來評分。
    //
    // SQL LIKE 對標點敏感：OCR 把 "V-KOOL" 讀成 "VKOOL" 時，'%VKOOL%' 在
    // 資料庫裡一筆都搜不到，候選名單是空的，再好的評分也沒機會發揮。
    // 認證產品僅約一千筆，全部評分的成本可接受；0.5 門檻與加權會把
    // 不相干的擋掉（以無關文字實測，不會產生任何結果）。
    if (candidates.isEmpty) {
      addAll(await db.getAllProducts(limit: 100000));
    }

    if (candidates.isEmpty) return [];

    // ── 評分（加權比對，由右往左：60% / 30% / 10%） ────────────
    final scored = <({TintProduct product, double score})>[];
    for (final product in candidates) {
      final score = parsed.scoreProduct(product.brand, product.model);
      // 門檻：≥ 50%
      if (score >= 0.50) scored.add((product: product, score: score));
    }

    if (scored.isEmpty) return [];

    // 排序：分數高者優先。同分時依序比
    //   ① 型號與某個 token 完全相同（SSR40M 應排在 SSR40 前面）
    //   ② 廠牌名有出現在 OCR 文字裡（JTN-AR?5 應排在 SUNMARK 前面）
    // Dart 的 sort 不保證穩定，同分一定要有明確的次要條件。
    final ocrNorm = _normKey(ocrText);
    final tokenKeys = parsed.tokens.map(_normKey).toSet();

    int exactModel(TintProduct p) => tokenKeys.contains(_normKey(p.model)) ? 1 : 0;
    int brandAffinity(TintProduct p) =>
        _brandAppearsInOcr(p.brand, ocrNorm) ? 1 : 0;

    scored.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      final byExact = exactModel(b.product) - exactModel(a.product);
      if (byExact != 0) return byExact;
      return brandAffinity(b.product) - brandAffinity(a.product);
    });

    // 最多回傳 3 筆
    return scored.take(3).map((s) => MatchResult(
          product: s.product,
          similarity: s.score,
          source: MatchSource.ocr,
          ocrText: ocrText,
        )).toList();
  }

  /// 去除非英數與非中文字符，用於同分排序時的比較。
  static final _nonKeyChar =
      RegExp(r'[^A-Z0-9一-鿿㐀-䶿]');

  static String _normKey(String s) =>
      s.toUpperCase().replaceAll(_nonKeyChar, '');

  /// 廠牌名開頭的英數字串（如 'JTN'、'GAST'）是否出現在 OCR 文字中。
  /// 用於同分排序；廠牌以中文開頭時回傳 false（視為無偏好）。
  static final _brandLead = RegExp(r'^[A-Z0-9]{2,}');

  static bool _brandAppearsInOcr(String brand, String ocrNorm) {
    final m = _brandLead.firstMatch(brand.toUpperCase());
    return m != null && ocrNorm.contains(m.group(0)!);
  }

  void _emitProgress(String msg) {
    state = state.copyWith(
      status: MatchStatus.loading,
      progressMessage: msg,
    );
  }

  void reset() => state = const ImageMatchState();
}

// ── Provider ────────────────────────────────────────────────────

final imageMatchProvider =
    StateNotifierProvider<ImageMatchNotifier, ImageMatchState>(
  (_) => ImageMatchNotifier(),
);
