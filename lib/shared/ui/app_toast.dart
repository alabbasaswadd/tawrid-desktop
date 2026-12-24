import 'dart:async';

import 'package:flutter/material.dart';

import 'package:tawrid_app/app/theme/app_spacing.dart';
import 'package:tawrid_app/app/theme/app_tokens_ext.dart';
import 'package:tawrid_app/app/theme/tokens.dart';
import 'package:tawrid_app/core/platform/platform_caps.dart';

import 'app_icon.dart';

/// نغمةُ التوست — تحكم لونه وأيقونته.
enum ToastTone { success, error, info, warning }

/// رسالةٌ عابرة في زاوية النافذة — بديلُ `SnackBar` على سطح المكتب.
///
/// شريطٌ يعبر أسفل الشاشة اصطلاحُ هاتف: الإبهامُ هناك والشاشةُ ضيّقة.
/// وعلى نافذةٍ عرضها ١٩٢٠ يقطع الشريطُ الممتدّ عرضَ الشاشة كلّه من أجل
/// جملةٍ من أربع كلمات، ويحجب ما تحته من جدول.
///
/// فهنا: بطاقاتٌ تتراكم في زاويةٍ واحدة، لكلٍّ زرُّ إغلاق، ولا تحجب
/// العمل. وتبقى على الهاتف `SnackBar` كما كانت — الاصطلاح الصحيح هناك.
class AppToast {
  const AppToast._();

  static void show(
    BuildContext context,
    String message, {
    ToastTone tone = ToastTone.info,
    Duration duration = const Duration(seconds: 4),
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final host = _ToastHostState.of(context);

    // لا مضيف — إمّا الهاتف وإمّا شجرةٌ خارج الهيكل (شاشة دخول مثلاً).
    // الرجوع إلى `SnackBar` أصدق من ابتلاع الرسالة.
    if (host == null) {
      _fallbackSnackBar(context, message, tone, actionLabel, onAction);
      return;
    }

    host.push(
      _ToastData(
        message: message,
        tone: tone,
        duration: duration,
        actionLabel: actionLabel,
        onAction: onAction,
      ),
    );
  }

  static void success(BuildContext context, String message) =>
      show(context, message, tone: ToastTone.success);

  static void error(BuildContext context, String message) =>
      show(context, message, tone: ToastTone.error, duration: const Duration(seconds: 6));

  static void info(BuildContext context, String message) =>
      show(context, message);

  static void warning(BuildContext context, String message) =>
      show(context, message, tone: ToastTone.warning);

  static void _fallbackSnackBar(
    BuildContext context,
    String message,
    ToastTone tone,
    String? actionLabel,
    VoidCallback? onAction,
  ) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final tk = context.tokens;
    final bg = switch (tone) {
      ToastTone.success => tk.success,
      ToastTone.error => context.colors.error,
      ToastTone.warning => tk.warning,
      ToastTone.info => tk.info,
    };
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: bg,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
        action: (actionLabel != null && onAction != null)
            ? SnackBarAction(
                label: actionLabel,
                textColor: Colors.white,
                onPressed: onAction,
              )
            : null,
      ),
    );
  }
}

class _ToastData {
  _ToastData({
    required this.message,
    required this.tone,
    required this.duration,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final ToastTone tone;
  final Duration duration;
  final String? actionLabel;
  final VoidCallback? onAction;

  final Key key = UniqueKey();
  Timer? timer;
}

/// يُركَّب مرّةً فوق الهيكل فيصير للتوست مكانٌ يظهر فيه.
///
/// يُهمَل على الهاتف: هناك تبقى `SnackBar` هي الاصطلاح، فيمرّر طفله كما هو.
class AppToastHost extends StatefulWidget {
  const AppToastHost({required this.child, super.key});

  final Widget child;

  @override
  State<AppToastHost> createState() => _ToastHostState();
}

class _ToastHostState extends State<AppToastHost> {
  final List<_ToastData> _items = [];

  static _ToastHostState? of(BuildContext context) {
    if (!kIsDesktopPlatform) return null;
    return context.findAncestorStateOfType<_ToastHostState>();
  }

  void push(_ToastData data) {
    setState(() {
      _items.add(data);
      // سقفٌ لئلّا يبتلع الرَّصُّ الشاشةَ حين تتوالى الأخطاء.
      while (_items.length > 4) {
        _items.removeAt(0).timer?.cancel();
      }
    });
    data.timer = Timer(data.duration, () => _dismiss(data));
  }

  void _dismiss(_ToastData data) {
    data.timer?.cancel();
    if (!mounted) return;
    setState(() => _items.remove(data));
  }

  @override
  void dispose() {
    for (final t in _items) {
      t.timer?.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsDesktopPlatform) return widget.child;

    return Stack(
      children: [
        widget.child,
        // نهايةُ القراءة أسفل النافذة — يسارٌ في RTL، بعيداً عن الشريط
        // الجانبي فلا يغطّي التنقّل.
        PositionedDirectional(
          end: AppSpacing.lg,
          bottom: AppSpacing.lg,
          child: IgnorePointer(
            ignoring: _items.isEmpty,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final t in _items)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: _ToastCard(
                      key: t.key,
                      data: t,
                      onClose: () => _dismiss(t),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ToastCard extends StatefulWidget {
  const _ToastCard({required this.data, required this.onClose, super.key});

  final _ToastData data;
  final VoidCallback onClose;

  @override
  State<_ToastCard> createState() => _ToastCardState();
}

class _ToastCardState extends State<_ToastCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: AppMotion.fast,
  )..forward();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final tk = context.tokens;

    final (Color accent, Color surface, AppIcons icon) = switch (widget.data.tone) {
      ToastTone.success => (tk.success, tk.successSurface, AppIcons.check),
      ToastTone.error => (cs.error, tk.dangerSurface, AppIcons.alertTriangle),
      ToastTone.warning => (tk.warning, tk.warningSurface, AppIcons.alertTriangle),
      ToastTone.info => (tk.info, tk.brandSurfaceSubtle, AppIcons.info),
    };

    final curve = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);

    return FadeTransition(
      opacity: curve,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.25),
          end: Offset.zero,
        ).animate(curve),
        child: Material(
          color: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 380),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: accent.withValues(alpha: 0.45)),
              // التوست سطحٌ طافٍ — فله ظلّ، بخلاف البطاقات المسطّحة.
              boxShadow: tk.navShadow,
            ),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm + 2,
              AppSpacing.sm,
              AppSpacing.sm + 2,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppIcon(icon, size: 18, color: accent),
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  child: Text(
                    widget.data.message,
                    style: context.text.bodySmall?.copyWith(color: cs.onSurface),
                  ),
                ),
                if (widget.data.actionLabel != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 28),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                      ),
                      foregroundColor: accent,
                    ),
                    onPressed: () {
                      widget.onClose();
                      widget.data.onAction?.call();
                    },
                    child: Text(widget.data.actionLabel!),
                  ),
                ],
                const SizedBox(width: AppSpacing.xs),
                _CloseButton(onTap: widget.onClose, color: cs.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onTap, required this.color});

  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'إغلاق',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: AppIcon(AppIcons.x, size: 14, color: color),
        ),
      ),
    );
  }
}
