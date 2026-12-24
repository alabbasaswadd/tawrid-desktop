import 'package:flutter/material.dart';

import 'package:tawrid_app/app/theme/app_spacing.dart';
import 'package:tawrid_app/app/theme/app_tokens_ext.dart';

import 'app_icon.dart';

/// محطّةٌ في مسار التنقّل. بلا [onTap] تكون المحطّة الحالية.
class Crumb {
  const Crumb(this.label, {this.onTap});

  final String label;
  final VoidCallback? onTap;

  bool get isCurrent => onTap == null;
}

/// مسارُ التنقّل — بديلُ زرّ الرجوع الدائري على سطح المكتب.
///
/// الزرُّ الدائري يقول «ارجع خطوة» ولا يقول من أين أتيت ولا إلى أين
/// تعود؛ وهو اصطلاحُ هاتفٍ وُضع لأن الشاشة لا تتّسع لأكثر منه. والمسار
/// يقول الاثنين ويُتيح القفزَ إلى أيّ محطّةٍ سابقة بنقرة.
///
/// وفي RTL يسير من اليمين إلى اليسار، فالشيفرون `chevronForwardRtl`
/// يشير إلى اتّجاه التدرّج — وهو يسارٌ على الشاشة.
class AppBreadcrumb extends StatelessWidget {
  const AppBreadcrumb({required this.crumbs, super.key});

  final List<Crumb> crumbs;

  @override
  Widget build(BuildContext context) {
    final tk = context.tokens;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      // المسارُ لا يُقصّ آخرَه حين يطول: الاسمُ الحالي هو أهمّ ما فيه.
      reverse: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < crumbs.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: AppIcon(
                  AppIcons.chevronForwardRtl,
                  size: 13,
                  color: tk.hint,
                ),
              ),
            _CrumbChip(crumb: crumbs[i]),
          ],
        ],
      ),
    );
  }
}

class _CrumbChip extends StatelessWidget {
  const _CrumbChip({required this.crumb});

  final Crumb crumb;

  @override
  Widget build(BuildContext context) {
    final tk = context.tokens;

    final text = Text(
      crumb.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: crumb.isCurrent
          ? context.text.titleSmall
          : context.text.bodySmall?.copyWith(color: tk.hint),
    );

    if (crumb.isCurrent) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: text,
      );
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: InkWell(
        onTap: crumb.onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: text,
        ),
      ),
    );
  }
}
