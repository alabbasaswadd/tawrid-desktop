import 'package:flutter/material.dart';

import 'package:tawrid_app/app/theme/app_spacing.dart';
import 'package:tawrid_app/app/theme/app_tokens_ext.dart';

import 'app_breadcrumb.dart';
import 'app_icon.dart';
import 'app_menu.dart';

/// يُعلن لأزرار الشريط أن المكان ضاق، فتكتفي بأيقوناتها.
///
/// الأزرارُ تُمرَّر مبنيّةً من الشاشة، فلا يستطيع الشريطُ تعديلَ
/// خصائصها. والنطاقُ يُبلّغها بدل ذلك — كلٌّ تقرأ وتقرّر.
class _CompactScope extends InheritedWidget {
  const _CompactScope({required this.compact, required super.child});

  final bool compact;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_CompactScope>()?.compact ??
      false;

  @override
  bool updateShouldNotify(_CompactScope old) => old.compact != compact;
}

/// زرٌّ في شريط الأوامر — أيقونةٌ ونصّ وتلميحٌ يحمل الاختصار.
///
/// المقاسُ مكتبيّ: ارتفاع ٣٠ وحشوٌ ضيّق. زرُّ الـ٤٨ بكسل وُضع لإبهامٍ
/// لا لمؤشّرٍ دقيق، وصفٌّ منه في شريطٍ علويّ يأكل ثُلثَ الترويسة.
class AppToolbarButton extends StatefulWidget {
  const AppToolbarButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.shortcut,
    this.tooltip,
    this.primary = false,
    this.danger = false,
    this.iconOnly = false,
    super.key,
  });

  final String label;

  /// `null` يُعطّل الزرّ — ويبقى ظاهراً. بندٌ يختفي يُفقِد اليدَ موضعَه.
  final VoidCallback? onPressed;
  final AppIcons? icon;

  /// نصُّ الاختصار كما يُكتب: `Ctrl+P`. يظهر داخل التلميح.
  final String? shortcut;

  /// شرحٌ يُكمل التسمية — ولماذا عُطِّل الزرّ إن كان معطَّلاً.
  final String? tooltip;

  final bool primary;
  final bool danger;

  /// يُخفي النصّ ويُبقي الأيقونة — للأزرار التي يكفيها رمزُها.
  /// التلميح حينئذٍ إجباريّ، ويتكفّل به هذا المكوّن.
  final bool iconOnly;

  @override
  State<AppToolbarButton> createState() => _AppToolbarButtonState();
}

class _AppToolbarButtonState extends State<AppToolbarButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final tk = context.tokens;
    final enabled = widget.onPressed != null;

    // النصُّ يسقط حين يضيق الشريط — والتلميحُ يبقى، فلا تُفقَد التسمية.
    final iconOnly =
        widget.iconOnly || (widget.icon != null && _CompactScope.of(context));

    final Color fg = !enabled
        ? tk.hint
        : widget.danger
            ? cs.error
            : widget.primary
                ? cs.onPrimary
                : cs.onSurface;

    final Color bg = !enabled
        ? Colors.transparent
        : widget.primary
            ? cs.primary
            : _hovered
                ? tk.surfaceAlt
                : Colors.transparent;

    final Color border = widget.primary
        ? cs.primary
        : enabled && _hovered
            ? tk.outlineStrong
            : cs.outline;

    final tip = [
      widget.tooltip ?? widget.label,
      if (widget.shortcut != null) '(${widget.shortcut})',
    ].join(' ');

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.icon != null)
          AppIcon(widget.icon!, size: 15, color: fg),
        if (widget.icon != null && !iconOnly) const SizedBox(width: 6),
        if (!iconOnly)
          Text(
            widget.label,
            style: context.text.labelMedium?.copyWith(color: fg),
          ),
      ],
    );

    return Tooltip(
      message: tip,
      waitDuration: const Duration(milliseconds: 400),
      child: MouseRegion(
        cursor:
            enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Semantics(
          button: true,
          enabled: enabled,
          label: widget.label,
          child: InkWell(
            onTap: widget.onPressed,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              height: 30,
              padding: EdgeInsets.symmetric(
                horizontal: iconOnly ? 7 : AppSpacing.md,
              ),
              decoration: BoxDecoration(
                color: bg,
                border: Border.all(color: border),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Center(child: content),
            ),
          ),
        ),
      ),
    );
  }
}

/// شريطُ الأوامر — بديلُ `InnerTopBar` و`AppBar` على سطح المكتب.
///
/// يُركَّب كـ`appBar` تماماً كسابقه، فالهجرةُ استبدالُ سطر:
///
/// ```dart
/// appBar: AppCommandBar(
///   crumbs: [Crumb('الطلبات', onTap: ...), const Crumb('طلب #١٢٤٨')],
///   actions: [AppToolbarButton(label: 'تصدير', ...)],
/// )
/// ```
///
/// الترتيبُ في RTL: المسارُ في بداية القراءة (يميناً) لأنه يقول «أين
/// أنت»، والإجراءاتُ في نهايتها (يساراً) لأنها تقول «ماذا تفعل» — وهو
/// نفسُ اصطلاح البطاقات في نظام التصميم.
class AppCommandBar extends StatelessWidget implements PreferredSizeWidget {
  const AppCommandBar({
    required this.crumbs,
    this.actions = const [],
    this.leading,
    this.status,
    this.showRefresh = false,
    this.onRefresh,
    super.key,
  });

  /// مسارُ التنقّل. محطّةٌ واحدة تعني شاشةً جذرية بلا أب.
  final List<Crumb> crumbs;

  /// أزرارُ الشاشة — تُرسَم في نهاية القراءة.
  final List<Widget> actions;

  /// عنصرٌ قبل المسار مباشرةً: شارةُ حالةٍ أو ما شابه.
  final Widget? leading;

  /// شارةٌ تلي المسار — حالةُ الطلب مثلاً.
  final Widget? status;

  /// زرُّ تحديثٍ جاهز مربوطٌ بـ`F5` — أكثرُ إجراءٍ تكراراً في شاشات
  /// القوائم، فلا يُعاد بناؤه في كل شاشة.
  final bool showRefresh;
  final VoidCallback? onRefresh;

  static const double height = 48;

  @override
  Size get preferredSize => const Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;

    return Material(
      color: cs.surface,
      child: SafeArea(
        bottom: false,
        child: Container(
          height: height,
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: cs.outline)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          // الشريطُ يُقاس قبل أن يُرسَم.
          //
          // كان جانبُ العنوان `Flexible` و`Spacer` يبتلع ما بقي، والأزرارُ
          // بمقاسها الكامل. فإن لم يبقَ شيء — ولوحُ التفاصيل داخل التقسيم
          // لا يزيد على نصف الشاشة — فاض الصفُّ وظهر الشريط المخطَّط.
          //
          // والآن: الأزرارُ تكتفي بأيقوناتها حين يضيق المكان، وجانبُ
          // العنوان يتقلّص ويُنقّط. فلا فيضَ ولا تسميةٌ تضيع — التلميحُ
          // يحملها.
          child: LayoutBuilder(
            builder: (context, box) {
              final actionCount = actions.length + (showRefresh ? 1 : 0);

              // كلُّ زرٍّ بنصّه نحوَ ١٠٠ بكسل، وبأيقونته وحدها نحوَ ٣٨.
              // ونُبقي ١٦٠ لاسم الشاشة على الأقل.
              final needFull = actionCount * 100 + 160;
              final compact = box.maxWidth < needFull;

              return Row(
                children: [
                  if (leading != null) ...[
                    leading!,
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  // `Expanded` لا `Flexible`+`Spacer`: هذا الجانب هو ما
                  // يتقلّص، وهو ما يملأ الفراغ حين يتّسع.
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(child: _Trail(crumbs: crumbs)),
                        if (status != null) ...[
                          const SizedBox(width: AppSpacing.sm),
                          Flexible(child: status!),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  _CompactScope(
                    compact: compact,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (showRefresh) ...[
                          AppToolbarButton(
                            label: 'تحديث',
                            icon: AppIcons.clock,
                            iconOnly: true,
                            shortcut: 'F5',
                            tooltip: 'تحديث البيانات',
                            onPressed: onRefresh,
                          ),
                          if (actions.isNotEmpty)
                            const SizedBox(width: AppSpacing.sm),
                        ],
                        for (var i = 0; i < actions.length; i++) ...[
                          if (i > 0) const SizedBox(width: AppSpacing.sm),
                          actions[i],
                        ],
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// تلميحٌ يحمل اختصاراً — للأزرار خارج شريط الأوامر.
class ShortcutTooltip extends StatelessWidget {
  const ShortcutTooltip({
    required this.label,
    required this.shortcut,
    required this.child,
    super.key,
  });

  final String label;
  final String shortcut;
  final Widget child;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: '$label ($shortcut)',
        waitDuration: const Duration(milliseconds: 400),
        child: child,
      );
}

/// موضعُ «أين أنت» في شريط الأوامر.
///
/// المسارُ الكامل كان يأكل عرضاً في كل شاشةٍ داخلية ليقول ما يقوله
/// الشريطُ الجانبي أصلاً: القسمُ مُبرَزٌ فيه على الدوام. فما بقي من
/// فائدته هو **العودة** — وتلك لا تحتاج شريطاً مفرودا.
///
/// فصار: اسمُ الشاشة وحده، وأيقونةٌ قبله تفتح المحطّاتِ السابقة قائمةً
/// عند الضغط. والمسارُ حاضرٌ متى طُلب، غائبٌ حين لا يُطلب.
class _Trail extends StatelessWidget {
  const _Trail({required this.crumbs});

  final List<Crumb> crumbs;

  @override
  Widget build(BuildContext context) {
    final current = crumbs.isEmpty ? null : crumbs.last;
    final ancestors = crumbs.length > 1
        ? crumbs.sublist(0, crumbs.length - 1)
        : const <Crumb>[];

    final title = Text(
      current?.label ?? '',
      style: context.text.titleSmall,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );

    if (ancestors.isEmpty) return title;

    // محطّةٌ واحدة = زرُّ رجوع، لا قائمةٌ من بندٍ واحد.
    //
    // وهي الحالةُ الغالبة في هذا البرنامج: «الطلبات › طلب»، «حسابي ›
    // الملف الشخصي»، «أدويتي › الكتالوج». وفتحُ قائمةٍ لتختار منها
    // خيارَها الوحيد مراسمُ بلا فائدة — نقرتان مكان نقرة.
    //
    // والقائمةُ تبقى لما عمُق مساره فعلاً (محطّتان فأكثر).
    final single = ancestors.length == 1 ? ancestors.first : null;

    final button = single != null
        ? AppToolbarButton(
            label: 'رجوع',
            icon: AppIcons.chevronBackRtl,
            iconOnly: true,
            shortcut: 'Alt+←',
            tooltip: single.onTap == null
                ? 'لا طريقَ للعودة من هنا'
                : 'رجوع إلى ${single.label}',
            onPressed: single.onTap,
          )
        : Builder(
            builder: (btnContext) => AppToolbarButton(
              label: 'المسار',
              icon: AppIcons.chevronBackRtl,
              iconOnly: true,
              tooltip: 'المسار — ${ancestors.map((c) => c.label).join(' › ')}',
              onPressed: () => showAppMenu(
                btnContext,
                title: 'المسار',
                anchorContext: btnContext,
                items: [
                  for (final c in ancestors)
                    AppMenuItem(
                      label: c.label,
                      icon: AppIcons.chevronBackRtl,
                      onTap: c.onTap,
                      disabledReason:
                          c.onTap == null ? 'لا طريقَ للعودة من هنا' : null,
                    ),
                ],
              ),
            ),
          );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button,
        const SizedBox(width: AppSpacing.sm),
        Flexible(child: title),
      ],
    );
  }
}
