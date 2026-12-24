import 'package:flutter/material.dart';

import 'package:tawrid_app/app/theme/app_spacing.dart';
import 'package:tawrid_app/app/theme/app_tokens_ext.dart';

import 'app_icon.dart';

/// نافذةٌ صغيرة تطفو فوق الشاشة، تُسحَب بترويستها وتُغلَق بزرّها.
///
/// للمحادثة أثناء العمل: اللوحُ الجانبي يُثبَّت على حافّةٍ واحدة ويحجب
/// ما تحته، والحوارُ المركزي يمنع العملَ حتى يُغلَق. وكلاهما خطأٌ هنا —
/// المراسلةُ أثناء مراجعة الطلبية سؤالٌ عن سطرٍ فيها، فيجب أن تبقى
/// الطلبيةُ مقروءةً **وأن يُزاح** صندوقُ المحادثة إن غطّى ما يُسأل عنه.
///
/// وهي غيرُ حاجزة: ما خلفها يبقى قابلاً للنقر والتمرير.
class AppFloatingWindow {
  const AppFloatingWindow._();

  /// يفتح نافذةً عائمة ويعيد مقبضَ إغلاقها.
  ///
  /// النداءُ الثاني بنفس [id] لا يفتح ثانيةً بل يرفع القائمةَ إلى
  /// الواجهة — فلا تتراكم نسخٌ من محادثةٍ واحدة.
  static OverlayEntry? open(
    BuildContext context, {
    required String id,
    required String title,
    required WidgetBuilder builder,
    String? subtitle,
    Size size = const Size(400, 520),
  }) {
    final overlay = Overlay.of(context, rootOverlay: true);

    final existing = _open[id];
    if (existing != null) {
      // موجودةٌ أصلاً: تُرفَع فوق ما بعدها بدل فتح نسخةٍ ثانية.
      existing.remove();
      overlay.insert(existing);
      return existing;
    }

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) => _FloatingWindow(
        title: title,
        subtitle: subtitle,
        size: size,
        onClose: () => close(id),
        child: Builder(builder: builder),
      ),
    );

    _open[id] = entry;
    overlay.insert(entry);
    return entry;
  }

  /// يُغلق نافذةً بمعرّفها. آمنٌ إن لم تكن مفتوحة.
  static void close(String id) {
    final e = _open.remove(id);
    e?.remove();
  }

  static bool isOpen(String id) => _open.containsKey(id);

  static final Map<String, OverlayEntry> _open = {};
}

class _FloatingWindow extends StatefulWidget {
  const _FloatingWindow({
    required this.title,
    required this.size,
    required this.onClose,
    required this.child,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final Size size;
  final VoidCallback onClose;
  final Widget child;

  @override
  State<_FloatingWindow> createState() => _FloatingWindowState();
}

class _FloatingWindowState extends State<_FloatingWindow> {
  Offset? _pos;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final tk = context.tokens;
    final screen = MediaQuery.sizeOf(context);

    // أول ظهور: قربَ نهاية القراءة أسفل الشاشة — حيث لا تحجب
    // الشريطَ الجانبي ولا ترويسةَ الشاشة.
    final start = Offset(
      AppSpacing.x2l,
      screen.height - widget.size.height - 56,
    );
    var pos = _pos ?? start;

    // لا تخرج عن النافذة مهما سُحبت: صندوقٌ نصفُه خارج الشاشة لا
    // يُقرأ ولا يُعاد.
    pos = Offset(
      pos.dx.clamp(0.0, (screen.width - widget.size.width).clamp(0.0, 1e6)),
      pos.dy.clamp(0.0, (screen.height - widget.size.height).clamp(0.0, 1e6)),
    );

    return Positioned(
      left: pos.dx,
      top: pos.dy,
      width: widget.size.width,
      height: widget.size.height,
      child: Material(
        color: cs.surface,
        elevation: 0,
        borderRadius: BorderRadius.circular(AppRadius.md),
        clipBehavior: Clip.antiAlias,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: tk.outlineStrong),
            // سطحٌ طافٍ فله ظلّ — كالقائمة والتوست.
            boxShadow: tk.navShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _TitleBar(
                title: widget.title,
                subtitle: widget.subtitle,
                onClose: widget.onClose,
                onDrag: (delta) => setState(() => _pos = pos + delta),
              ),
              Expanded(child: widget.child),
            ],
          ),
        ),
      ),
    );
  }
}

class _TitleBar extends StatelessWidget {
  const _TitleBar({
    required this.title,
    required this.onClose,
    required this.onDrag,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final VoidCallback onClose;
  final ValueChanged<Offset> onDrag;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;

    return MouseRegion(
      // الترويسةُ هي المقبض — ومؤشّرُ النقل يقول ذلك قبل المحاولة.
      cursor: SystemMouseCursors.move,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanUpdate: (d) => onDrag(d.delta),
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.xs,
            AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: cs.primary,
            border: Border(bottom: BorderSide(color: cs.outline)),
          ),
          child: Row(
            children: [
              AppIcon(AppIcons.messageSquare, size: 16, color: cs.onPrimary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelMedium
                          ?.copyWith(color: cs.onPrimary),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.labelSmall?.copyWith(
                          color: cs.onPrimary.withValues(alpha: 0.7),
                        ),
                      ),
                  ],
                ),
              ),
              Tooltip(
                message: 'إغلاق',
                child: InkWell(
                  onTap: onClose,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: AppIcon(
                      AppIcons.x,
                      size: 14,
                      color: cs.onPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// زرُّ المحادثة — فقّاعةٌ تفتح نافذةً عائمة وتُغلقها.
class AppChatBubbleButton extends StatelessWidget {
  const AppChatBubbleButton({
    required this.onPressed,
    this.tooltip = 'مراسلة',
    this.badge = false,
    this.enabled = true,
    super.key,
  });

  final VoidCallback onPressed;
  final String tooltip;
  final bool badge;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final tk = context.tokens;

    return Tooltip(
      message: tooltip,
      child: MouseRegion(
        cursor:
            enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: InkWell(
          onTap: enabled ? onPressed : null,
          borderRadius: BorderRadius.circular(AppRadius.full),
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: enabled ? tk.brandSurface : Colors.transparent,
              shape: BoxShape.circle,
              border: Border.all(
                color: enabled ? cs.primary : cs.outline,
              ),
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Center(
                  child: AppIcon(
                    AppIcons.messageSquare,
                    size: 15,
                    color: enabled ? cs.primary : tk.hint,
                  ),
                ),
                if (badge)
                  PositionedDirectional(
                    top: -1,
                    end: -1,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: tk.danger,
                        shape: BoxShape.circle,
                        border: Border.all(color: cs.surface, width: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
