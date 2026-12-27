// 「關於」視窗下方的聲明、聯絡方式與隱私權政策連結。
//
// App Store 審查指南 1.5 要求 App 內要能找到聯絡方式。

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

const kContactEmail = 'sch666@gmail.com';
const kPrivacyPolicyUrl =
    'https://jefflgk.github.io/Insulating-paper/privacy.html';
const kUnofficialNotice = '本 App 為個人開發的第三方查詢工具，與車輛安全審驗中心（VSCC）及任何政府機關均無官方關係。'
    '查詢結果僅供參考，完整資訊以 VSCC 網站為準。';

class AboutSection extends StatelessWidget {
  const AboutSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 28),
        const Text(kUnofficialNotice,
            style: TextStyle(fontSize: 13, height: 1.5)),
        const SizedBox(height: 8),
        _LinkRow(
          icon: Icons.mail_outline,
          label: '聯絡開發者：$kContactEmail',
          uri: Uri(scheme: 'mailto', path: kContactEmail),
          copyText: kContactEmail,
        ),
        _LinkRow(
          icon: Icons.privacy_tip_outlined,
          label: '隱私權政策',
          uri: Uri.parse(kPrivacyPolicyUrl),
          copyText: kPrivacyPolicyUrl,
        ),
      ],
    );
  }
}

class _LinkRow extends StatefulWidget {
  final IconData icon;
  final String label;
  final Uri uri;
  final String copyText;

  const _LinkRow({
    required this.icon,
    required this.label,
    required this.uri,
    required this.copyText,
  });

  @override
  State<_LinkRow> createState() => _LinkRowState();
}

class _LinkRowState extends State<_LinkRow> {
  bool _copied = false;

  Future<void> _open() async {
    var opened = false;
    try {
      opened = await launchUrl(widget.uri,
          mode: LaunchMode.externalApplication);
    } catch (_) {
      // 視為無法開啟，改用複製
    }
    if (opened) return;
    // 裝置沒有設定郵件或瀏覽器時，複製到剪貼簿讓使用者自行貼上。
    await Clipboard.setData(ClipboardData(text: widget.copyText));
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Semantics(
      link: true,
      child: InkWell(
        onTap: _open,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Icon(widget.icon, size: 18, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _copied ? '無法直接開啟，已複製：${widget.copyText}' : widget.label,
                  style: TextStyle(fontSize: 15, color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
