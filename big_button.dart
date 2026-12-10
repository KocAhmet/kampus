import 'package:flutter/material.dart';

/// Az gören ve ekran okuyucu (TalkBack) kullanan kişiler için büyük,
/// yüksek kontrastlı düğme.
class BigButton extends StatelessWidget {
  final String label;
  final String? hint;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Color background;
  final Color foreground;
  final bool expand;

  const BigButton({
    super.key,
    required this.label,
    this.hint,
    this.icon,
    this.onPressed,
    this.background = const Color(0xFFFFD600),
    this.foreground = Colors.black,
    this.expand = false,
  });

  @override
  Widget build(BuildContext context) {
    final button = ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: background,
        foregroundColor: foreground,
        disabledBackgroundColor: Colors.grey.shade800,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) Icon(icon, size: 44),
          if (icon != null) const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );

    final sized = expand
        ? SizedBox.expand(child: button)
        : SizedBox(width: double.infinity, child: button);

    return Semantics(
      button: true,
      label: label,
      hint: hint,
      excludeSemantics: true,
      onTap: onPressed,
      child: Padding(padding: const EdgeInsets.all(6), child: sized),
    );
  }
}
