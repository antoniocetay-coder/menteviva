import 'package:flutter/material.dart';
import '../services/cloze_parser.dart';
import '../theme/app_theme.dart';

class ClozeText extends StatelessWidget {
  final String text;
  final bool reveal;
  final TextStyle? style;
  final TextAlign textAlign;

  const ClozeText({
    super.key,
    required this.text,
    required this.reveal,
    this.style,
    this.textAlign = TextAlign.center,
  });

  @override
  Widget build(BuildContext context) {
    final segments = ClozeParser.parse(text);
    final baseStyle = style ?? Theme.of(context).textTheme.headlineSmall;
    final theme = Theme.of(context);

    return RichText(
      textAlign: textAlign,
      text: TextSpan(
        style: baseStyle?.copyWith(color: theme.colorScheme.onSurface),
        children: segments.map((seg) {
          if (!seg.isBlank) {
            return TextSpan(text: seg.text);
          }

          if (!reveal) {
            final label = (seg.hint != null && seg.hint!.isNotEmpty)
                ? ' ${seg.hint} '
                : '  ...  ';
            return WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: theme.colorScheme.primary.withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  label,
                  style: baseStyle?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: (baseStyle.fontSize ?? 20) * 0.85,
                  ),
                ),
              ),
            );
          }

          return WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 3),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: AppTheme.secondary.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                seg.text,
                style: baseStyle?.copyWith(
                  color: AppTheme.secondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
