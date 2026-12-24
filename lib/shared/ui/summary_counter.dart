import 'package:flutter/material.dart';
import 'package:tawrid_app/app/theme/app_spacing.dart';
import 'package:tawrid_app/app/theme/app_tokens_ext.dart';

import 'app_icon.dart';

// عداد مختصر لملخص العمل (Figma: عداد ملخص): رقم + تسمية + أيقونة دائرية
// على سطح العلامة. يُستخدم في صف أو شبكة ثنائية.
class SummaryCounter extends StatelessWidget {
  const SummaryCounter({
    required this.value,
    required this.label,
    required this.icon,
    this.onTap,
    this.delta,
    this.deltaTooltip,
    super.key,
  });

  final String value;
  final String label;
  final AppIcons icon;
  final VoidCallback? onTap;

  /// تغيُّرُ المؤشّر عن المدّة التي قبله، نسبةً مئوية.
  ///
  /// موجبٌ يصعد وسالبٌ يهبط، و`null` يعني «لا مقارنةَ هنا» — لا صفراً.
  /// والفرقُ بينهما معنىً: الصفرُ يقول «لم يتغيّر»، والعدمُ يقول «لا
  /// سابقةَ نقيس عليها».
  ///
  /// رقمٌ وحده لا يقول شيئاً: «١٢ طلبية» جيّدةٌ لمستودعٍ وسيّئةٌ لآخر،
  /// وإنّما يُعرف حالُه بما كان عليه.
  final double? delta;

  /// ما يُقال حين يُحام على سهم التغيُّر — المدّةُ المقيسُ عليها.
  final String? deltaTooltip;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final t = context.tokens;
    return Material(
      color: cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: cs.outline),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: AppSpacing.lg,
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: t.brandSurface,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: AppIcon(icon, size: 18, color: cs.primary),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Flexible(
                          child: Text(
                            value,
                            style: context.priceStyle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (delta != null) ...[
                          const SizedBox(width: AppSpacing.xs),
                          _Delta(value: delta!, tooltip: deltaTooltip),
                        ],
                      ],
                    ),
                    Text(
                      label,
                      style: context.text.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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

/// سهمُ التغيُّر ونسبتُه.
class _Delta extends StatelessWidget {
  const _Delta({required this.value, this.tooltip});

  final double value;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final tk = context.tokens;

    // الصعودُ أخضرُ والهبوطُ أحمر، والثباتُ رماديٌّ بلا سهم: سهمٌ
    // لتغيُّرٍ مقدارُه صفرٌ يقول حركةً لم تقع.
    final flat = value.abs() < 0.5;
    final up = value > 0;
    final color = flat ? tk.hint : (up ? tk.success : tk.danger);

    final text = flat ? '— ثابت' : '${up ? '▲' : '▼'} ${value.abs().round()}٪';

    final chip = Text(
      text,
      style: context.text.labelSmall?.copyWith(
        color: color,
        fontWeight: FontWeight.w700,
      ),
    );

    if (tooltip == null) return chip;
    return Tooltip(message: tooltip!, child: chip);
  }
}
