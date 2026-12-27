// 無障礙（WCAG）相關的配色工具。
//
// WCAG 2.1 AA 對一般文字要求 4.5:1 的對比度（大字 3:1）。
// test/a11y_contrast_test.dart 會把 APP 實際用到的配色組合塞進一個合成畫面，
// 跑 meetsGuideline(textContrastGuideline) 把不合格的組合抓出來。
//
// 這裡集中定義「文字用」的顏色。Material 的 Colors.grey / Colors.orange 等
// 預設色階是為了「視覺強調」而非「可讀性」挑的，直接當白底上的文字色一律
// 不到 4.5:1，所以文字請用下面這幾個常數，不要直接用 Colors.xxx。
//
// 括號內的比值為白底（#FFFFFF）上的實測對比度。
//
// 深色模式：kTextXxx 是照白底挑的深色，放在深色介面上只剩 2.3 ~ 3.4:1。
// widget 裡請一律用檔案下方的 `context.textXxx`，它會依目前主題自動選用
// kTextXxx（淺色）或 kTextXxxDark（深色）。只有「底色固定、不隨主題變」的
// 地方（例如固定淺灰底、固定深綠按鈕）才直接用 kTextXxx。

import 'package:flutter/material.dart';

/// 次要說明文字的中性灰（= grey.shade700）。白底 6.2:1。
///
/// 取代 `Colors.grey`（#9E9E9E，僅 2.7:1）。選 shade700 而非剛好過關的
/// shade600（4.6:1），是因為同一組文字也會出現在淺橘色提示區塊上
/// （#FFF7EB，shade600 在那裡只有 4.3:1，不合格）。
const Color kTextSecondary = Color(0xFF616161);

/// 統計／尾註用的藍灰（= blueGrey.shade600）。白底 5.4:1。
///
/// 取代 `Colors.blueGrey`（#607D8B，4.4:1，差一點點）。
const Color kTextBlueGrey = Color(0xFF546E7A);

/// 正向／成功狀態的綠（= green.shade800）。白底 5.1:1。
///
/// 取代 `Colors.green`（#4CAF50，僅 2.8:1）。
///
/// 白字壓在這個顏色上也是 5.1:1，所以它同時可以當主要按鈕的底色
/// （原本「符合」按鈕用 Colors.green 配白字，只有 2.8:1）。
const Color kTextSuccess = Color(0xFF2E7D32);

/// 資訊／中性強調的藍（= blue.shade800）。白底 5.8:1。
///
/// 取代 `Colors.blue`（#2196F3，僅 3.1:1）。選 shade800 而非剛好過關的
/// shade700（4.6:1），和其他幾個常數保留一致的安全邊際。
const Color kTextInfo = Color(0xFF1565C0);

/// 其他／次要分類的紫（= Colors.purple 原值）。白底 6.3:1。
///
/// 這個顏色本來就達 AA，色值未調整；列成常數只是為了讓統計對話框那組
/// 色彩編碼統一走這裡，不要再直接寫 Colors.purple。
const Color kTextPurple = Color(0xFF9C27B0);

/// 警告文字的深橘（= deepOrange.shade900）。白底 7.0:1、淺橘底 5.3:1。
///
/// 取代 `Colors.orange`（#FF9800）當文字色的用法——它在淺橘色提示區塊上
/// 只有 2.0:1，是全 APP 最嚴重的一處。圖示仍可用原本的 Colors.orange，
/// WCAG 的文字對比度規範不涵蓋圖示。
const Color kTextWarning = Color(0xFFBF360C);

// ── 深色模式用的亮色 ────────────────────────────────────────────────
//
// 色相與上面的淺色版對應，明度提高到在 M3 深色主題的各種底色（頁面、
// bottom sheet、dialog、淺橘／淺綠提示區塊、選取中的列）上都超過 4.5:1，
// 由 test/a11y_contrast_test.dart 逐組驗證。

/// [kTextSecondary] 的深色模式版（= grey.shade400）。
const Color kTextSecondaryDark = Color(0xFFBDBDBD);

/// [kTextBlueGrey] 的深色模式版（= blueGrey.shade200）。
const Color kTextBlueGreyDark = Color(0xFFB0BEC5);

/// [kTextSuccess] 的深色模式版（= green.shade300）。
const Color kTextSuccessDark = Color(0xFF81C784);

/// [kTextInfo] 的深色模式版（= blue.shade300）。
const Color kTextInfoDark = Color(0xFF64B5F6);

/// [kTextPurple] 的深色模式版（= purple.shade200）。
const Color kTextPurpleDark = Color(0xFFCE93D8);

/// [kTextWarning] 的深色模式版（= orange.shade300）。
const Color kTextWarningDark = Color(0xFFFFB74D);

/// 依目前主題的明暗取用文字色。淺色模式回傳的就是 kTextXxx 原值。
extension AppTextColors on BuildContext {
  Color _pick(Color light, Color dark) =>
      Theme.of(this).brightness == Brightness.dark ? dark : light;

  Color get textSecondary => _pick(kTextSecondary, kTextSecondaryDark);
  Color get textBlueGrey => _pick(kTextBlueGrey, kTextBlueGreyDark);
  Color get textSuccess => _pick(kTextSuccess, kTextSuccessDark);
  Color get textInfo => _pick(kTextInfo, kTextInfoDark);
  Color get textPurple => _pick(kTextPurple, kTextPurpleDark);
  Color get textWarning => _pick(kTextWarning, kTextWarningDark);
}

/// 在 `Colors.black87` 與 `Colors.white` 之間挑對比度較高者。
///
/// 徽章（_StatChip / _CertChip）的底色由資料決定，字色得跟著算。原本各畫面
/// 用 `color.computeLuminance() > 0.4` 這個固定門檻判斷，但 deepOrange.400
/// (#FF7043) 的相對亮度是 0.333，落在門檻之下而選到白字，對比只有 2.7:1；
/// 改成直接比較兩種字色的對比度後會選到黑字，變成 6.7:1。
///
/// blueGrey.400 (#78909C) 同樣從白字 3.4:1 變成黑字 5.6:1。
/// 其餘較亮的底色（黃、灰、淺紅）本來就選黑字，結果不變。
Color bestTextColorOn(Color background) {
  final bgLuminance = background.computeLuminance();

  double ratioFor(Color foreground) {
    final fgLuminance = foreground.computeLuminance();
    final lighter =
        fgLuminance > bgLuminance ? fgLuminance : bgLuminance;
    final darker = fgLuminance > bgLuminance ? bgLuminance : fgLuminance;
    return (lighter + 0.05) / (darker + 0.05);
  }

  return ratioFor(Colors.black87) >= ratioFor(Colors.white)
      ? Colors.black87
      : Colors.white;
}
