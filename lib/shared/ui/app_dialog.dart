import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:tawrid_app/app/theme/app_spacing.dart';
import 'package:tawrid_app/app/theme/app_tokens_ext.dart';
import 'package:tawrid_app/core/platform/platform_caps.dart';

import 'app_button.dart';
import 'app_icon.dart';
import 'app_text_field.dart';

/// عرضُ الحوار على سطح المكتب — ثابتٌ بحسب نوع المحتوى لا بحسب الشاشة.
///
/// حوارٌ يتمدّد بعرض النافذة يُقرأ سطراً طوله ألفُ بكسل؛ والمقاسُ المحدَّد
/// سلفاً هو ما يجعل حواراتِ البرنامج تبدو عائلةً واحدة.
enum AppModalSize {
  /// تأكيدٌ أو حقلٌ واحد.
  narrow(420),

  /// نموذجٌ قصير.
  medium(560),

  /// نموذجٌ بعمودين أو جدولٌ صغير.
  wide(720),

  /// معالجٌ أو مراجعةُ استيراد.
  full(960);

  const AppModalSize(this.width);
  final double width;
}

/// يفتح سطحاً مشروطاً: حوارٌ مركزي على سطح المكتب، وورقةٌ صاعدة على الهاتف.
///
/// هذه هي الدالّة التي تحلّ محلّ `showModalBottomSheet` في الشاشات.
/// الورقةُ الصاعدة اصطلاحُ لمسٍ وُضع لأن الإبهام أسفل الشاشة والشاشةُ
/// ضيّقة؛ وعلى نافذةٍ عرضها ١٩٢٠ تصير شريطاً يزحف من الأسفل بلا سبب.
/// والشاشةُ لا تعرف أين تعمل: تنادي نداءً واحداً ويُختار الشكلُ لها.
///
/// ```dart
/// final ok = await showAppModal<bool>(
///   context,
///   title: 'موظّف جديد',
///   size: AppModalSize.medium,
///   builder: (_) => const _UserFormSheet(),
/// );
/// ```
Future<T?> showAppModal<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  String? title,
  AppModalSize size = AppModalSize.medium,
  bool dismissible = true,
  bool transparentSurface = false,
}) {
  if (!kIsDesktopPlatform) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: dismissible,
      enableDrag: dismissible,
      backgroundColor:
          transparentSurface ? Colors.transparent : context.colors.surface,
      shape: transparentSurface
          ? null
          : const RoundedRectangleBorder(
              borderRadius:
                  BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
            ),
      builder: builder,
    );
  }

  // محتوىً يرسم سطحَه بنفسه: يُعطى حوارٌ شفّاف بلا ترويسة، وإلّا طُلي
  // سطحان أحدُهما فوق الآخر — مربّعٌ خلف محتوىً مدوَّر الزوايا.
  if (transparentSurface) {
    return showDialog<T>(
      context: context,
      barrierDismissible: dismissible,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(AppSpacing.x2l),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: size.width,
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.86,
          ),
          child: Builder(builder: builder),
        ),
      ),
    );
  }

  return showDialog<T>(
    context: context,
    // `Esc` يُغلق الحوار عبر هذا العَلَم — Flutter يربطه بـDismissIntent.
    barrierDismissible: dismissible,
    builder: (ctx) => AppDialogFrame(
      title: title,
      size: size,
      dismissible: dismissible,
      // المحتوى الممرَّر من الشاشات يمرّر نفسه غالباً (نموذجٌ أو قائمة).
      scrollable: false,
      child: Builder(builder: builder),
    ),
  );
}

/// إطارُ الحوار المكتبي: عنوانٌ أعلى، ومحتوى، وزرُّ إغلاق.
///
/// يُستعمل مباشرةً حين يُبنى الحوار بيد؛ و[showAppModal] يلفّ به محتواه.
class AppDialogFrame extends StatelessWidget {
  const AppDialogFrame({
    required this.child,
    this.title,
    this.size = AppModalSize.medium,
    this.actions = const [],
    this.dismissible = true,
    this.scrollable = true,
    super.key,
  });

  final Widget child;
  final String? title;
  final AppModalSize size;

  /// يمرّر الجسمَ حين يطول. يُطفأ لمحتوىً يمرّر نفسه (قائمةٌ أو جدول)،
  /// وإلّا تداخل تمريرٌ داخل تمرير.
  final bool scrollable;

  /// أزرارُ التذييل — محاذاتُها نهايةُ القراءة، والخطرُ يتميّز بلونه.
  final List<Widget> actions;
  final bool dismissible;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;

    return Dialog(
      backgroundColor: cs.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: cs.outline),
      ),
      insetPadding: const EdgeInsets.all(AppSpacing.x2l),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: size.width,
          // لا يتجاوز الحوارُ ارتفاع النافذة: محتوىً طويل يمرّر داخله.
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null)
              _DialogTitleBar(title: title!, dismissible: dismissible),
            // الجسمُ يمرّر: ارتفاعُ الحوار مسقوفٌ بـ٨٦٪ من النافذة،
            // ورسالةٌ طويلة أو تكبيرُ خطٍّ أو نافذةٌ قصيرة تتجاوزه —
            // فيفيض التخطيط بدل أن يُقرأ باقيه.
            Flexible(
              child: scrollable
                  ? SingleChildScrollView(child: child)
                  : child,
            ),
            if (actions.isNotEmpty) _DialogFooter(actions: actions),
          ],
        ),
      ),
    );
  }
}

class _DialogTitleBar extends StatelessWidget {
  const _DialogTitleBar({required this.title, required this.dismissible});

  final String title;
  final bool dismissible;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: cs.outline)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: context.text.titleSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (dismissible)
            Tooltip(
              message: 'إغلاق (Esc)',
              child: InkWell(
                onTap: () => Navigator.of(context).maybePop(),
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: AppIcon(
                    AppIcons.x,
                    size: 16,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DialogFooter extends StatelessWidget {
  const _DialogFooter({required this.actions});

  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: context.tokens.surfaceAlt,
        border: Border(top: BorderSide(color: cs.outline)),
      ),
      child: Row(
        // نهايةُ القراءة — يسارٌ في RTL، حيث تستقرّ العينُ آخرَ السطر.
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          for (var i = 0; i < actions.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.sm),
            actions[i],
          ],
        ],
      ),
    );
  }
}

/// حوارات جاهزة — تأكيدٌ وإدخال.
abstract final class AppDialog {
  /// سؤالٌ بجوابين. يعود `true` للتأكيد، و`false`/`null` للإلغاء.
  ///
  /// `Enter` يؤكّد و`Esc` يُلغي — ولا يُجعل زرُّ الخطر هو المُفعَّل
  /// بـ`Enter`: حذفٌ يقع بضغطةٍ عابرة ليس تأكيداً.
  static Future<bool> confirm(
    BuildContext context, {
    required String title,
    required String message,
    String confirmLabel = 'تأكيد',
    String cancelLabel = 'إلغاء',
    bool danger = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        final body = Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Text(message, style: context.text.bodyMedium),
        );

        final frame = AppDialogFrame(
          title: title,
          size: AppModalSize.narrow,
          actions: [
            AppButton(
              label: cancelLabel,
              variant: AppButtonVariant.text,
              compact: true,
              // `fullWidth` الافتراضية true تُنتج عرضاً لا نهائياً داخل
              // صفّ التذييل، فتسقط الشاشة بـBoxConstraints غير صالحة.
              fullWidth: false,
              onPressed: () => Navigator.pop(ctx, false),
            ),
            AppButton(
              label: confirmLabel,
              variant: danger
                  ? AppButtonVariant.danger
                  : AppButtonVariant.filled,
              compact: true,
              fullWidth: false,
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ],
          child: body,
        );

        if (danger) return frame;

        // `Enter` للتأكيد غير الخطِر وحده.
        return Shortcuts(
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.enter): _ConfirmIntent(),
            SingleActivator(LogicalKeyboardKey.numpadEnter): _ConfirmIntent(),
          },
          child: Actions(
            actions: {
              _ConfirmIntent: CallbackAction<_ConfirmIntent>(
                onInvoke: (_) {
                  Navigator.pop(ctx, true);
                  return null;
                },
              ),
            },
            child: Focus(autofocus: true, child: frame),
          ),
        );
      },
    );
    return result ?? false;
  }

  /// حقلٌ واحد في حوار. يعود بالنصّ، أو `null` إن أُلغي.
  static Future<String?> prompt(
    BuildContext context, {
    required String title,
    String? message,
    String? note,
    String? label,
    String? hint,
    String? initialValue,
    String confirmLabel = 'حفظ',
    String cancelLabel = 'إلغاء',
    TextInputType? keyboardType,
    bool obscureText = false,
    String? Function(String value)? validate,
  }) {
    // المتحكّم يملكه الودجت لا هذه الدالّة: التخلّصُ منه في
    // `whenComplete` يقع لحظةَ `pop` — وحركةُ خروج الحوار ما زالت
    // تُعيد بناء الحقل، فيُستعمل متحكّمٌ مُتلَف ويرمي التطبيق.
    return showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => _PromptDialog(
        title: title,
        message: message,
        note: note,
        label: label,
        hint: hint,
        initialValue: initialValue,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        keyboardType: keyboardType,
        obscureText: obscureText,
        validate: validate,
      ),
    );
  }
}

class _ConfirmIntent extends Intent {
  const _ConfirmIntent();
}

class _PromptDialog extends StatefulWidget {
  const _PromptDialog({
    required this.title,
    required this.confirmLabel,
    required this.cancelLabel,
    this.initialValue,
    this.message,
    this.note,
    this.label,
    this.hint,
    this.keyboardType,
    this.obscureText = false,
    this.validate,
  });

  final String title;

  /// سطرٌ يسبق الحقل — يقول ما هذا الحقل ولمن.
  final String? message;

  /// سطرٌ يليه — تنبيهٌ أو أثرٌ جانبيّ يجب أن يُعرَف قبل الحفظ.
  final String? note;

  final String? label;
  final String? hint;
  final String? initialValue;
  final String confirmLabel;
  final String cancelLabel;
  final TextInputType? keyboardType;
  final bool obscureText;
  final String? Function(String value)? validate;

  @override
  State<_PromptDialog> createState() => _PromptDialogState();
}

class _PromptDialogState extends State<_PromptDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialValue ?? '');
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _controller.text.trim();
    final err = widget.validate?.call(value);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogFrame(
      title: widget.title,
      size: AppModalSize.narrow,
      actions: [
        AppButton(
          label: widget.cancelLabel,
          variant: AppButtonVariant.text,
          compact: true,
          fullWidth: false,
          onPressed: () => Navigator.pop(context),
        ),
        AppButton(
          label: widget.confirmLabel,
          compact: true,
          fullWidth: false,
          onPressed: _submit,
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.message != null) ...[
              Text(widget.message!, style: context.text.bodyMedium),
              const SizedBox(height: AppSpacing.md),
            ],
            AppTextField(
              controller: _controller,
              label: widget.label,
              hint: widget.hint,
              keyboardType: widget.keyboardType,
              obscure: widget.obscureText,
              autofocus: true,
              // `Enter` يحفظ — الحقلُ الواحد لا يحتاج سطراً ثانياً.
              onSubmitted: (_) => _submit(),
              onChanged: (_) {
                // الخطأُ يزول بأول تصحيح، لا عند إعادة الضغط.
                if (_error != null) setState(() => _error = null);
              },
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(
                  _error!,
                  style: context.text.labelSmall
                      ?.copyWith(color: context.colors.error),
                ),
              ),
            if (widget.note != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  widget.note!,
                  style: context.text.labelSmall
                      ?.copyWith(color: context.tokens.hint),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
