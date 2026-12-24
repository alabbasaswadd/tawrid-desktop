import 'package:flutter/material.dart';

import 'package:tawrid_app/app/theme/app_spacing.dart';
import 'package:tawrid_app/app/theme/app_tokens_ext.dart';

/// مخطّطاتُ اللوحة — أعمدةٌ بالزمن، وشريطٌ بالحالة.
///
/// مبنيّةٌ بالودجات لا بالرسم اليدوي: أربعةَ عشرَ عموداً لا تحتاج
/// لوحةَ رسم، والودجةُ تأتي بالتمرير والتلميح والثيم مجّاناً — ولو
/// رُسمت بـ`CustomPainter` لوجب أن نكتب هذا كلَّه بأيدينا.
///
/// وكلُّها تقرأ لونَها من الثيم، فتعمل في الوضعين.

// ─────────────────────────────────────────────────────────────────────
// نقطةٌ على محور الزمن
// ─────────────────────────────────────────────────────────────────────

/// عمودٌ واحد: قيمتُه، وما يُكتب تحته، وما يُقال في تلميحه.
@immutable
class ChartBar {
  const ChartBar({
    required this.value,
    required this.label,
    this.tooltip,
    this.emphasized = false,
  });

  final num value;

  /// ما يُكتب تحت العمود — يومٌ أو شهر. يُختصر إن ضاق.
  final String label;

  /// ما يقوله العمود حين يُحام عليه. بلا هذا لا يُعرف رقمُه.
  final String? tooltip;

  /// عمودٌ يُلوَّن بلون العلامة — «اليوم» عادةً.
  final bool emphasized;
}

/// مخطّطُ أعمدة بسيط.
///
/// الزمنُ يجري من بداية القراءة إلى نهايتها: في العربية يمينٌ إلى
/// يسار، فالأقدمُ يميناً والأحدثُ يساراً. وهذا ما يفعله [Directionality]
/// بالصفّ تلقائياً، فلا نعكس القائمة بأيدينا.
class AppBarChart extends StatelessWidget {
  const AppBarChart({
    required this.bars,
    this.height = 120,
    this.emptyMessage = 'لا حركةَ في هذه المدّة',
    super.key,
  });

  final List<ChartBar> bars;

  /// ارتفاعُ منطقة الأعمدة وحدها — دون سطر العناوين تحتها.
  final double height;

  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final tk = context.tokens;

    if (bars.isEmpty) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            emptyMessage,
            style: context.text.bodySmall?.copyWith(color: tk.hint),
          ),
        ),
      );
    }

    // الأعلى يملأ الارتفاع، والباقي نسبةٌ منه.
    //
    // والقسمةُ على صفرٍ واردة: مستودعٌ بلا حركةٍ في المدّة كلّها قيمُه
    // أصفار. فتُجعل الواحدةَ، فتُرسم الأعمدةُ كلُّها بأدنى ارتفاع.
    final peak = bars.fold<num>(0, (m, b) => b.value > m ? b.value : m);
    final scale = peak <= 0 ? 1.0 : peak.toDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < bars.length; i++) ...[
                if (i > 0) const SizedBox(width: 3),
                Expanded(
                  child: _Bar(
                    bar: bars[i],
                    fraction: bars[i].value / scale,
                    maxHeight: height,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        // خطُّ الأساس: بلا عارضةٍ تبدو الأعمدةُ معلّقةً في فراغ.
        Container(height: 1, color: cs.outline),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            for (var i = 0; i < bars.length; i++) ...[
              if (i > 0) const SizedBox(width: 3),
              Expanded(
                child: Text(
                  bars[i].label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: context.text.labelSmall?.copyWith(
                    color: bars[i].emphasized ? cs.primary : tk.hint,
                    fontWeight: bars[i].emphasized ? FontWeight.w700 : null,
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.bar,
    required this.fraction,
    required this.maxHeight,
  });

  final ChartBar bar;
  final double fraction;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final tk = context.tokens;

    // أدنى ارتفاعٍ ملموس: يومٌ بلا طلبٍ يبقى له أثرٌ يُرى، وإلّا بدا
    // كأنّ اليومَ غائبٌ من المحور لا كأنّه كان صفراً.
    final h = bar.value <= 0 ? 2.0 : (fraction * (maxHeight - 4)).clamp(3.0, maxHeight);

    final column = Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        height: h,
        decoration: BoxDecoration(
          color: bar.value <= 0
              ? cs.outline
              : (bar.emphasized ? cs.primary : tk.brandSurface),
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadius.sm),
          ),
        ),
      ),
    );

    final tip = bar.tooltip;
    if (tip == null) return column;

    // التلميحُ يحمل الرقم: العمودُ يقول «أكثر أو أقلّ» ولا يقول «كم».
    return Tooltip(
      message: tip,
      waitDuration: const Duration(milliseconds: 200),
      // منطقةُ الإحامة تشمل عمودَ الفراغ كلَّه لا العمودَ المرسوم:
      // يومٌ بصفرٍ ارتفاعُه بكسلان، ولا يُصاب بفأرة.
      child: SizedBox(height: maxHeight, child: column),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────
// شريطُ المسار
// ─────────────────────────────────────────────────────────────────────

/// شريحةٌ في شريط المسار.
@immutable
class PipelineSegment {
  const PipelineSegment({
    required this.label,
    required this.count,
    required this.color,
    this.onTap,
  });

  final String label;
  final int count;
  final Color color;
  final VoidCallback? onTap;
}

/// شريطٌ واحد يقول أين يقف العمل.
///
/// بديلُ المخطّط الدائري: الدائرةُ تُقارن المساحاتِ بالعين وهي مقارنةٌ
/// رديئة، والشريطُ يُقارن الأطوالَ وهي أصدق. ولأن الحالات متسلسلة —
/// بانتظار ثمّ تجهيز ثمّ شحن — فالشريطُ يحكي ترتيبها أيضاً.
class AppPipelineBar extends StatelessWidget {
  const AppPipelineBar({
    required this.segments,
    this.height = 10,
    this.emptyMessage = 'لا طلباتٍ مفتوحة',
    super.key,
  });

  final List<PipelineSegment> segments;
  final double height;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    final tk = context.tokens;
    final live = segments.where((s) => s.count > 0).toList();
    final total = live.fold<int>(0, (s, e) => s + e.count);

    if (total == 0) {
      return Text(
        emptyMessage,
        style: context.text.bodySmall?.copyWith(color: tk.hint),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.full),
          child: SizedBox(
            height: height,
            child: Row(
              // الشرائحُ تملأ ارتفاع الشريط.
              //
              // بلا هذا يُحاذي الصفُّ أبناءه إلى وسطه ويمنحهم ارتفاعاً
              // مُرخىً، و`ColoredBox` بلا ابنٍ يأخذ حينئذٍ أصغرَ ما
              // يُسمح به — صفراً. فيُرسم المفتاحُ وحدَه ولا شريطَ فوقه.
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final s in live)
                  Expanded(
                    flex: s.count,
                    child: Tooltip(
                      message: '${s.label}: ${s.count}',
                      child: ColoredBox(color: s.color),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        // المفتاح: شريطٌ بلا مفتاحٍ ألوانٌ بلا معنى.
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.xs,
          children: [
            for (final s in live) _LegendDot(segment: s),
          ],
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.segment});

  final PipelineSegment segment;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // النقطةُ في بداية القراءة — اصطلاحُ الشارات في هذا التطبيق.
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: segment.color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(
          '${segment.label} ${segment.count}',
          style: context.text.labelSmall,
        ),
      ],
    );

    if (segment.onTap == null) return row;
    return InkWell(
      onTap: segment.onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: row,
      ),
    );
  }
}
