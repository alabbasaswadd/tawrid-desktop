import 'package:flutter/material.dart';

import 'package:tawrid_app/app/theme/app_spacing.dart';
import 'package:tawrid_app/app/theme/app_tokens_ext.dart';
import 'package:tawrid_app/app/theme/tokens.dart';
import 'package:tawrid_app/core/platform/platform_caps.dart';

import 'app_icon.dart';

/// لوحٌ جانبيّ ينزلق من نهاية القراءة ولا يحجب ما خلفه.
///
/// للمحتوى الطويل الذي يُرافق الشاشة ولا يحلّ محلّها: تصفيةٌ، محادثةٌ،
/// تعليقاتٌ، منتقي مناطق. الحوارُ المركزي يحجب الجدول الذي تُصفّيه —
/// وهو بالضبط ما يُراد النظرُ إليه أثناء التصفية.
///
/// وعلى الهاتف يعود ورقةً صاعدة بكامل الارتفاع: اللوحُ الجانبي هناك
/// يترك عموداً من أربعين بكسل لا ينفع شيئاً.
Future<T?> showAppSidePanel<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  String? title,
  String? subtitle,
  double width = 420,
  bool dismissible = true,
}) {
  if (!kIsDesktopPlatform) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: dismissible,
      enableDrag: dismissible,
      backgroundColor: context.colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.92,
        child: _PanelBody(
          title: title,
          subtitle: subtitle,
          dismissible: dismissible,
          child: Builder(builder: builder),
        ),
      ),
    );
  }

  return Navigator.of(context, rootNavigator: true).push<T>(
    _SidePanelRoute<T>(
      width: width,
      dismissible: dismissible,
      builder: (ctx) => _PanelBody(
        title: title,
        subtitle: subtitle,
        dismissible: dismissible,
        child: Builder(builder: builder),
      ),
    ),
  );
}

/// مسارٌ شفّاف ينزلق من نهاية القراءة — و`Esc` يُغلقه كأيّ حوار.
class _SidePanelRoute<T> extends PopupRoute<T> {
  _SidePanelRoute({
    required this.builder,
    required this.width,
    required this.dismissible,
  });

  final WidgetBuilder builder;
  final double width;
  final bool dismissible;

  @override
  Color? get barrierColor => Colors.black.withValues(alpha: 0.28);

  @override
  bool get barrierDismissible => dismissible;

  @override
  String? get barrierLabel => 'إغلاق اللوح';

  @override
  Duration get transitionDuration => AppMotion.normal;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return Align(
      // نهايةُ القراءة — يسارٌ في RTL، بعيداً عن الشريط الجانبي.
      alignment: AlignmentDirectional.centerEnd,
      child: SizedBox(
        width: width,
        height: double.infinity,
        child: Semantics(
          scopesRoute: true,
          explicitChildNodes: true,
          child: builder(context),
        ),
      ),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOut);
    return SlideTransition(
      position: Tween<Offset>(
        begin: Offset(rtl ? -1 : 1, 0),
        end: Offset.zero,
      ).animate(curved),
      child: child,
    );
  }
}

class _PanelBody extends StatelessWidget {
  const _PanelBody({
    required this.child,
    required this.dismissible,
    this.title,
    this.subtitle,
  });

  final Widget child;
  final bool dismissible;
  final String? title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final tk = context.tokens;

    return Material(
      color: cs.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Container(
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title!,
                          style: context.text.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (subtitle != null && subtitle!.isNotEmpty)
                          Text(
                            subtitle!,
                            style: context.text.labelSmall
                                ?.copyWith(color: tk.hint),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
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
            ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// يغلّف محتوىً طويلاً فيتبع غلافَه: ورقةٌ قابلة للسحب على الهاتف، ولوحٌ
/// يملأ ارتفاعَه على سطح المكتب.
///
/// `DraggableScrollableSheet` أداةُ ورقةٍ صاعدة لا أداةُ محتوى: داخل حوارٍ
/// أو لوحٍ جانبيّ ترسم نفسها كسرياً من ارتفاع أبيها وتلتصق بأسفله. وهذا
/// الغلاف يُبقيها حيث تنفع ويرفعها حيث تضرّ، بسطرٍ واحد في كل شاشة.
///
/// ويُمرَّر `ScrollController` فارغاً على سطح المكتب — فالقائمة تمرّر
/// نفسها بلا متحكّمٍ خارجي.
class AdaptiveSheetBody extends StatelessWidget {
  const AdaptiveSheetBody({
    required this.builder,
    this.initialChildSize = 0.7,
    this.minChildSize = 0.4,
    this.maxChildSize = 0.92,
    super.key,
  });

  final Widget Function(BuildContext context, ScrollController? controller)
      builder;

  final double initialChildSize;
  final double minChildSize;
  final double maxChildSize;

  @override
  Widget build(BuildContext context) {
    if (kIsDesktopPlatform) return builder(context, null);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: initialChildSize,
      minChildSize: minChildSize,
      maxChildSize: maxChildSize,
      builder: builder,
    );
  }
}
