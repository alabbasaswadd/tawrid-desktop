import 'package:flutter/material.dart';

import 'package:tawrid_app/app/theme/app_spacing.dart';
import 'package:tawrid_app/app/theme/app_tokens_ext.dart';
import 'package:tawrid_app/core/platform/platform_caps.dart';

import 'app_icon.dart';

/// بندٌ في قائمة الأوامر.
class AppMenuItem {
  const AppMenuItem({
    required this.label,
    required this.onTap,
    this.icon,
    this.shortcut,
    this.danger = false,
    this.disabledReason,
    this.startsGroup = false,
  });

  /// فاصلٌ بين مجموعتين — يُبعد الخطِرَ عمّا قبله.
  const AppMenuItem.separator()
      : label = '',
        onTap = null,
        icon = null,
        shortcut = null,
        danger = false,
        disabledReason = null,
        startsGroup = true;

  final String label;

  /// `null` مع [disabledReason] يعني بنداً معطَّلاً ظاهراً.
  final VoidCallback? onTap;
  final AppIcons? icon;
  final String? shortcut;
  final bool danger;

  /// لماذا لا يُتاح هذا البند الآن — يظهر تلميحاً عند المرور.
  ///
  /// البندُ غير المتاح يُعطَّل ولا يختفي: قائمةٌ تتبدّل بنودُها بين فتحةٍ
  /// وأخرى تُفقد اليدَ موضعَها، وتترك المستخدم يبحث عمّا لم يعد موجوداً
  /// بلا أن يعرف أنه مُنع ولا لماذا.
  final String? disabledReason;

  final bool startsGroup;

  bool get isSeparator => label.isEmpty && onTap == null && startsGroup;
  bool get isEnabled => onTap != null;
}

/// يفتح قائمةَ أوامر عند موضعٍ في الشاشة.
///
/// [position] عالميٌّ بالبكسل — يُمرَّر من `details.globalPosition` في
/// الزرّ الأيمن، أو يُترك فارغاً فتُفتح تحت [anchorContext].
///
/// وعلى الهاتف تعود ورقةً صاعدة: القائمةُ المنسدلة هناك هدفٌ صغير لإصبع.
Future<void> showAppMenu(
  BuildContext context, {
  required List<AppMenuItem> items,
  String? title,
  Offset? position,
  BuildContext? anchorContext,
}) async {
  if (!kIsDesktopPlatform) {
    return showModalBottomSheet<AppMenuItem>(
      context: context,
      backgroundColor: context.colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (title != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.page,
                    AppSpacing.sm,
                    AppSpacing.page,
                    AppSpacing.sm,
                  ),
                  child: Text(title, style: context.text.titleSmall),
                ),
              for (final item in items)
                _MenuRow(
                  item: item,
                  dense: false,
                  onSelected: () => Navigator.pop(ctx, item),
                ),
            ],
          ),
        ),
      ),
    ).then((chosen) => chosen?.onTap?.call());
  }

  final overlay =
      Overlay.of(context).context.findRenderObject()! as RenderBox;

  Offset target = position ?? Offset.zero;
  if (position == null && anchorContext != null) {
    final box = anchorContext.findRenderObject() as RenderBox?;
    if (box != null) {
      // أسفلَ الزرّ لا فوقه، ومحاذيةً لبداية القراءة.
      target = box.localToGlobal(
        Offset(0, box.size.height + 4),
        ancestor: overlay,
      );
    }
  }

  // ملاحظةٌ دُفعَ ثمنُها: القائمةُ تردّ البندَ المختار، ولا تُنفِّذه
  // في مكانها.
  //
  // كان البندُ يُنفَّذ فورَ الضغط بعد أمرِ الإغلاق مباشرةً — وأمرُ
  // الإغلاق يبدأ انزياحاً لا ينتهي في اللحظة نفسها، فالقائمةُ تبقى
  // فوق المكدّس بعضَ إطارات. فإن كان البندُ رجوعاً إلى شاشة، وقع
  // رجوعُه على القائمةِ المنزاحة لا على الشاشة، فلا يحدث شيء.
  //
  // فننتظر زوالَها، ثم نُنفِّذ.
  final chosen = await showDialog<AppMenuItem>(
    context: context,
    barrierColor: Colors.transparent,
    barrierDismissible: true,
    builder: (ctx) => _AnchoredMenu(
      position: target,
      overlaySize: overlay.size,
      title: title,
      items: items,
    ),
  );
  chosen?.onTap?.call();
}

/// يضع القائمة عند الموضع، ويردّها داخل النافذة إن تجاوزت حافّتها.
class _AnchoredMenu extends StatelessWidget {
  const _AnchoredMenu({
    required this.position,
    required this.overlaySize,
    required this.items,
    this.title,
  });

  final Offset position;
  final Size overlaySize;
  final List<AppMenuItem> items;
  final String? title;

  static const double _width = 262;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;

    // في RTL يُحاذى الموضعُ بحافّة القائمة اليمنى.
    double left = rtl ? position.dx - _width : position.dx;
    double top = position.dy;

    // لا تخرج عن النافذة: قائمةٌ نصفُها خارج الشاشة بنودُها غيرُ قابلة
    // للضغط، والمستخدم لا يعرف أنها هناك.
    if (left < AppSpacing.sm) left = AppSpacing.sm;
    if (left + _width > overlaySize.width - AppSpacing.sm) {
      left = overlaySize.width - _width - AppSpacing.sm;
    }
    if (overlaySize.height - top - AppSpacing.md < 160) {
      top = (overlaySize.height - 160 - AppSpacing.md).clamp(0.0, top);
    }

    // سقفُ الارتفاع يُحسب بعد تصحيح `top` ولا يقلّ عن الصفر. وهو
    // إلزاميّ لا تجميلي: `Positioned` بعرضٍ وحده يترك الارتفاع بلا حدّ،
    // و«منفذُ عرضٍ رأسيّ بارتفاعٍ غير محدود» يرمي.
    final maxH =
        (overlaySize.height - top - AppSpacing.md).clamp(160.0, double.infinity);

    // `SizedBox.expand` ضرورية لا تزيين: كومةٌ كلُّ أبنائها موضَّعون
    // تنكمش إلى أصغر مقاسٍ ممكن، فتُرسَم القائمةُ خارج حدودها ويفيض
    // التخطيط بعشرات آلاف البكسلات.
    return SizedBox.expand(
      child: Stack(
        children: [
          Positioned(
            left: left,
            top: top,
            width: _width,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxH),
              child: _MenuSurface(title: title, items: items),
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuSurface extends StatelessWidget {
  const _MenuSurface({required this.items, this.title});

  final List<AppMenuItem> items;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final tk = context.tokens;

    return Material(
      color: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: tk.outlineStrong),
          // القائمةُ سطحٌ طافٍ — فلها ظلّ، بخلاف البطاقات المسطّحة.
          boxShadow: tk.navShadow,
        ),
        padding: const EdgeInsets.all(5),
        // قائمةٌ أطولَ من النافذة تمرّر بدل أن تفيض.
        child: SingleChildScrollView(
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(9, 5, 9, 7),
                child: Text(
                  title!,
                  style: context.text.labelSmall?.copyWith(color: tk.hint),
                ),
              ),
            for (final item in items)
              _MenuRow(
                item: item,
                dense: true,
                onSelected: () => Navigator.of(context).pop(item),
              ),
          ],
          ),
        ),
      ),
    );
  }
}

class _MenuRow extends StatefulWidget {
  const _MenuRow({
    required this.item,
    required this.dense,
    required this.onSelected,
  });

  final AppMenuItem item;
  final bool dense;
  final VoidCallback onSelected;

  @override
  State<_MenuRow> createState() => _MenuRowState();
}

class _MenuRowState extends State<_MenuRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final tk = context.tokens;
    final item = widget.item;

    if (item.isSeparator) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
        child: Divider(height: 1, color: cs.outline),
      );
    }

    final enabled = item.isEnabled;
    final fg = !enabled
        ? tk.hint
        : item.danger
            ? cs.error
            : cs.onSurface;

    final bg = !enabled
        ? Colors.transparent
        : _hovered
            ? (item.danger ? tk.dangerSurface : tk.brandSurfaceSubtle)
            : Colors.transparent;

    final row = Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: widget.dense ? 9 : AppSpacing.page,
        vertical: widget.dense ? 7 : AppSpacing.md,
      ),
      child: Row(
        children: [
          if (item.icon != null) ...[
            AppIcon(item.icon!, size: 16, color: fg),
            const SizedBox(width: AppSpacing.sm + 1),
          ],
          Expanded(
            child: Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.bodySmall?.copyWith(color: fg),
            ),
          ),
          if (item.shortcut != null) ...[
            const SizedBox(width: AppSpacing.sm),
            Text(
              item.shortcut!,
              textDirection: TextDirection.ltr,
              style: context.text.labelSmall?.copyWith(color: tk.hint),
            ),
          ],
        ],
      ),
    );

    final tappable = MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        // البندُ المعطَّل يبتلع الضغطة ولا يمرّرها: بلا ذلك تنفذ إلى
        // الحاجز خلف القائمة فتُغلقها — فيبدو المعطَّلُ كأنه «ألغى»،
        // وتختفي القائمةُ جواباً على ضغطةٍ يُفترض ألّا تفعل شيئاً.
        behavior: HitTestBehavior.opaque,
        onTap: enabled
            ? widget.onSelected
            : () {},
        child: row,
      ),
    );

    // البندُ المعطَّل يقول سببَه — وإلّا بدا عطلاً في البرنامج.
    if (!enabled && item.disabledReason != null) {
      return Tooltip(message: item.disabledReason!, child: tappable);
    }
    return tappable;
  }
}

/// يجعل أيَّ عنصرٍ قابلاً للنقر بالزرّ الأيمن ففتحِ قائمةِ سياق.
///
/// النقرُ الأيمن هو مدخلُ السياق في ويندوز، وكان التطبيق خالياً منه:
/// فكان فتحُ الطلب ثم زرُّ «⋯» ثم ورقةٌ صاعدة — ثلاثُ خطواتٍ لما هو
/// خطوةٌ واحدة في كل برنامجٍ آخر.
class AppContextMenu extends StatelessWidget {
  const AppContextMenu({
    required this.child,
    required this.itemsBuilder,
    this.title,
    super.key,
  });

  final Widget child;
  final List<AppMenuItem> Function() itemsBuilder;
  final String? title;

  @override
  Widget build(BuildContext context) {
    if (!kIsDesktopPlatform) return child;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onSecondaryTapUp: (details) => showAppMenu(
        context,
        items: itemsBuilder(),
        title: title,
        position: details.globalPosition,
      ),
      // الضغطُ المطوّل يفتحها أيضاً — لمن يصل بلوحةِ لمسٍ بزرٍّ واحد.
      onLongPressStart: (details) => showAppMenu(
        context,
        items: itemsBuilder(),
        title: title,
        position: details.globalPosition,
      ),
      child: child,
    );
  }
}
