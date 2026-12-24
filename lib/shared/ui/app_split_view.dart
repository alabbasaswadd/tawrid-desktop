import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:tawrid_app/app/theme/app_spacing.dart';
import 'package:tawrid_app/app/theme/app_tokens_ext.dart';

import 'app_icon.dart';

/// تقسيمٌ رئيسيّ/تفاصيل — القائمة تبقى والمحدَّد يُرسَم بجانبها.
///
/// أكبرُ مكسبِ استخدامٍ مفرد في تحويل هذا التطبيق إلى برنامج سطح مكتب:
/// الدفعُ إلى شاشةٍ كاملة يعني «ادخل ← ارجع ← ادخل» عشراتِ المرّات في
/// اليوم، وكلُّ رجوعٍ يُعيد تحميل القائمة ويُفقد موضعَ التمرير. وهنا
/// يُفتح الصفُّ في اللوح المجاور، و`↓` ينتقل إلى الذي يليه بلا رجوع.
///
/// ودون [breakpoint] يختفي اللوح ويُسلَّم الأمر إلى [onNarrowActivate]:
/// نصفُ شاشةٍ لتفاصيلَ على نافذةٍ ضيّقة لا يكفي أيّاً منهما.
class AppSplitView extends StatefulWidget {
  const AppSplitView({
    required this.master,
    required this.detail,
    this.placeholder,
    this.minMasterWidth = 360,
    this.minDetailWidth = 420,
    this.initialMasterFraction = 0.42,
    this.breakpoint,
    this.storageKey,
    super.key,
  });

  /// القائمة — تبقى ظاهرةً دائماً.
  final Widget master;

  /// تفاصيلُ المحدَّد. `null` يعني ألّا شيء محدَّداً، فيُعرض [placeholder].
  final Widget? detail;

  final Widget? placeholder;

  final double minMasterWidth;
  final double minDetailWidth;

  /// نصيبُ القائمة من العرض عند أول فتح.
  final double initialMasterFraction;

  /// تحت هذا العرض يُعرض [master] وحده.
  ///
  /// يُترك فارغاً فيُشتقّ من حدَّي اللوحين: متى اتّسع المكانُ لأقلّ ما
  /// يحتاجانه معاً مع فسحة، صار التقسيم ممكناً. ورقمٌ ثابت كبير كان
  /// يُبقي الشاشةَ لوحاً واحداً على نافذةٍ تتّسع للوحين — وهو ما حدث
  /// في المحادثات: ١٣٠٠ عتبةً بينما يحتاج اللوحان ٧٦٠.
  ///
  /// ويُمرَّر صراحةً حين يحتاج اللوحُ الرئيسي أكثرَ من حدّه الأدنى —
  /// جدولٌ بستّة أعمدة مثلاً.
  final double? breakpoint;

  /// العتبةُ الفعليّة.
  double get _threshold =>
      breakpoint ?? (minMasterWidth + minDetailWidth + 60);

  /// هل ينقسم لوحٌ بهذا العرض؟
  ///
  /// تُنادى من الشاشة لتُقرّر: أتفتح المحدَّد في اللوح المجاور أم تدفع
  /// شاشةً كاملة؟ والسؤالُ واحد، فيجب أن يكون الجوابُ واحداً.
  ///
  /// وكانت الشاشاتُ تسأله بـ`context.isWide` — عتبةٌ على عرض **النافذة**
  /// مقدارُها ١٥٠٠، بينما يقرّر التقسيمُ على عرض **لوح المحتوى**. فعلى
  /// نافذةٍ بينهما ينقسم اللوحُ ثم يدفع النقرُ شاشةً كاملة فوقه.
  static bool splitsAt(
    double width, {
    double minMasterWidth = 360,
    double minDetailWidth = 420,
    double? breakpoint,
  }) =>
      width >= (breakpoint ?? (minMasterWidth + minDetailWidth + 60));

  /// يحفظ موضعَ القاسم بين الجلسات. غيابه يُبقيه مؤقّتاً.
  final String? storageKey;

  @override
  State<AppSplitView> createState() => _AppSplitViewState();
}

class _AppSplitViewState extends State<AppSplitView> {
  late double _fraction = widget.initialMasterFraction;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final key = widget.storageKey;
    if (key == null) return;
    final prefs = await SharedPreferences.getInstance();
    final v = prefs.getDouble('split_$key');
    if (v != null && mounted) setState(() => _fraction = v);
  }

  Future<void> _persist() async {
    final key = widget.storageKey;
    if (key == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('split_$key', _fraction);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= widget._threshold;
        if (!wide) return widget.master;

        // القاسمُ لا يسمح لأيّ لوحٍ بالاختفاء: لوحٌ بعرض عشرين بكسلاً
        // ليس لوحاً، وسحبُه إلى الحافّة يُفقد القائمةَ بلا طريقٍ لردّها.
        final minF = widget.minMasterWidth / box.maxWidth;
        final maxF = 1 - (widget.minDetailWidth / box.maxWidth);
        final f = maxF <= minF ? minF : _fraction.clamp(minF, maxF);

        final masterW = box.maxWidth * f;

        return Row(
          children: [
            SizedBox(width: masterW, child: widget.master),
            _Divider(
              dragging: _dragging,
              onDragStart: () => setState(() => _dragging = true),
              onDragUpdate: (dx) {
                setState(() {
                  // RTL: السحبُ يساراً يوسّع القائمة التي على اليمين.
                  final dir = Directionality.of(context) == TextDirection.rtl
                      ? -1
                      : 1;
                  _fraction =
                      (_fraction + (dx * dir) / box.maxWidth).clamp(minF, maxF);
                });
              },
              onDragEnd: () {
                setState(() => _dragging = false);
                _persist();
              },
            ),
            Expanded(
              child: widget.detail ??
                  widget.placeholder ??
                  const AppSplitPlaceholder(),
            ),
          ],
        );
      },
    );
  }
}

class _Divider extends StatefulWidget {
  const _Divider({
    required this.dragging,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  final bool dragging;
  final VoidCallback onDragStart;
  final ValueChanged<double> onDragUpdate;
  final VoidCallback onDragEnd;

  @override
  State<_Divider> createState() => _DividerState();
}

class _DividerState extends State<_Divider> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final active = _hovered || widget.dragging;

    return MouseRegion(
      cursor: SystemMouseCursors.resizeLeftRight,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) => widget.onDragStart(),
        onHorizontalDragUpdate: (d) => widget.onDragUpdate(d.delta.dx),
        onHorizontalDragEnd: (_) => widget.onDragEnd(),
        // منطقةُ الإمساك أعرضُ من الخطّ المرسوم: خطٌّ بعرض بكسلٍ واحد
        // هدفٌ لا يكاد يُصاب بالفأرة.
        child: SizedBox(
          width: 9,
          height: double.infinity,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: active ? 3 : 1,
              color: active ? cs.primary : cs.outline,
            ),
          ),
        ),
      ),
    );
  }
}

/// ما يُعرض في لوح التفاصيل قبل اختيار شيء.
class AppSplitPlaceholder extends StatelessWidget {
  const AppSplitPlaceholder({
    this.message = 'اختر صفّاً لعرض تفاصيله',
    this.icon = AppIcons.clipboardList,
    super.key,
  });

  final String message;
  final AppIcons icon;

  @override
  Widget build(BuildContext context) {
    final tk = context.tokens;
    return ColoredBox(
      color: tk.surfaceAlt.withValues(alpha: 0.4),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(icon, size: 30, color: tk.hint.withValues(alpha: 0.5)),
            const SizedBox(height: AppSpacing.md),
            Text(
              message,
              textAlign: TextAlign.center,
              style: context.text.bodySmall?.copyWith(color: tk.hint),
            ),
          ],
        ),
      ),
    );
  }
}
