import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:tawrid_app/app/theme/app_spacing.dart';
import 'package:tawrid_app/app/theme/app_tokens_ext.dart';
import 'package:tawrid_app/app/theme/tokens.dart';

import 'app_icon.dart';
import 'app_shortcuts.dart';

const _kSideNavCollapsedKey = 'side_nav_collapsed';

/// هل الشريط الجانبي مطويّ — يُحفَظ بين الجلسات.
///
/// برنامجُ سطح المكتب يُفتَح كل صباح؛ وإعدادٌ يُعاد ضبطُه كل مرّة ليس
/// إعداداً. يُحفَظ كما يُحفَظ وضعُ الثيم وحجمُ الخط.
class SideNavCollapsedController extends Notifier<bool> {
  @override
  bool build() {
    _load();
    return false;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final v = prefs.getBool(_kSideNavCollapsedKey);
    if (v != null) state = v;
  }

  Future<void> toggle() async {
    state = !state;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kSideNavCollapsedKey, state);
  }
}

final sideNavCollapsedProvider =
    NotifierProvider<SideNavCollapsedController, bool>(
  SideNavCollapsedController.new,
);

/// بندٌ في الشريط الجانبي.
class AppSideNavItem {
  const AppSideNavItem({
    required this.icon,
    required this.label,
    this.showBadge = false,
    this.badgeCount,
    this.group,
    this.branch,
  });

  final AppIcons icon;
  final String label;

  /// نقطةٌ بلا رقم — لغير المقروء حين لا يُعرف عدده.
  final bool showBadge;

  /// عددٌ فوق الأيقونة. يُفضَّل على [showBadge] متى عُرف الرقم: «٣ طلبات
  /// جديدة» قرارٌ، و«هناك شيء» ليس قراراً.
  final int? badgeCount;

  /// فرعُ الهيكل الذي يفتحه هذا البند.
  ///
  /// يفصل ترتيبَ العرض عن ترتيب الفروع: العروضُ فرعٌ أُضيف آخراً فلا
  /// يصحّ أن تُعرَض آخراً. وحين يُترك فارغاً يكون موضعُ البند هو فرعَه.
  final int? branch;

  /// عنوانُ المجموعة التي يبدأها هذا البند — يُرسَم فوقه فاصلاً وعنواناً.
  /// يُغفَل حين يكون null فيتبع البندُ ما قبله.
  final String? group;
}

/// شريطُ التنقّل الجانبي — هيكلُ التطبيق الدائم على سطح المكتب.
///
/// كان خمسةَ أزرارٍ مسطّحة هي تبويباتُ الهاتف نفسها منقولةً إلى العمود.
/// وهنا صار شريطَ سطحِ مكتب: مجموعاتٌ بعناوين، وحالةُ مرورٍ للفأرة،
/// وتلميحٌ يحمل اختصارَ القسم، وطيٌّ إلى عمودِ أيقوناتٍ يُحفَظ، وهويّةُ
/// المستخدم في الأسفل حيث يتوقّعها مستخدمُ ويندوز.
class AppSideNav extends ConsumerWidget {
  const AppSideNav({
    required this.items,
    required this.currentIndex,
    required this.onTap,
    this.title = 'توريد',
    this.subtitle,
    this.footer,
    super.key,
  });

  final List<AppSideNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  final String title;

  /// سطرٌ تحت الاسم — اسمُ المستودع مثلاً.
  final String? subtitle;

  /// يُرسَم أسفل الشريط: هويّةُ المستخدم وخروجُه.
  final Widget? footer;

  static const double expandedWidth = AppBreakpoints.desktopSideNavWidth;
  static const double collapsedWidth = 60;

  /// أضيقُ عرضٍ يحتمله التخطيطُ الموسَّع.
  ///
  /// الصفُّ الموسَّع يحتاج ٦٩ بكسلاً (حشوٌ ٤٠ وأيقونةٌ ١٩ وفجوةٌ ١٠)،
  /// والترويسةُ وهويّةُ المستخدم أكثر. وما دون هذا يُرسَم مطويّاً.
  static const double _tightBelow = 120;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = context.colors;
    final collapsed = ref.watch(sideNavCollapsedProvider);

    return AnimatedContainer(
      duration: AppMotion.fast,
      curve: Curves.easeOut,
      width: collapsed ? collapsedWidth : expandedWidth,
      height: double.infinity,
      color: cs.primary,
      // التخطيطُ يتبع العرضَ المقيس لا العَلَم.
      //
      // العَلَمُ يتبدّل في إطارٍ واحد بينما يُحرّك `AnimatedContainer`
      // العرضَ على مئةٍ وخمسين مِلّي. فعند التوسيع كانت البنودُ تُرسَم
      // موسَّعةً داخل حاويةٍ ما زالت بستّين بكسلاً — فيفيض كلُّ بندٍ
      // تسعةَ بكسلات وتفيض هويّةُ المستخدم أربعةً وعشرين.
      child: LayoutBuilder(
        builder: (context, box) {
          final tight = box.maxWidth < _tightBelow;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(
                title: title,
                subtitle: subtitle,
                collapsed: tight,
                onToggle: () =>
                    ref.read(sideNavCollapsedProvider.notifier).toggle(),
              ),
              const SizedBox(height: AppSpacing.xs),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    for (var i = 0; i < items.length; i++) ...[
                      if (items[i].group != null)
                        _GroupLabel(
                          label: items[i].group!,
                          collapsed: tight,
                        ),
                      _SideNavItem(
                        item: items[i],
                        active: (items[i].branch ?? i) == currentIndex,
                        collapsed: tight,
                        shortcut: i < 9 ? sectionShortcutLabel(i) : null,
                        onTap: () => onTap(items[i].branch ?? i),
                      ),
                    ],
                  ],
                ),
              ),
              if (footer != null) ...[
                Divider(
                  height: 1,
                  color: cs.onPrimary.withValues(alpha: 0.15),
                ),
                footer!,
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.subtitle,
    required this.collapsed,
    required this.onToggle,
  });

  final String title;
  final String? subtitle;
  final bool collapsed;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;

    final logo = ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Image.asset(
        'assets/images/logo.jpg',
        width: 30,
        height: 30,
        fit: BoxFit.cover,
      ),
    );

    // مطويّاً: الشعارُ ثم زرُّ التوسيع تحته. وضعُ الزرّ في الصفّ وحده
    // كان يُخفيه عند الطيّ — فيُطوى الشريط بلا طريقٍ لفتحه.
    if (collapsed) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.sm,
        ),
        child: Column(
          children: [
            logo,
            const SizedBox(height: AppSpacing.sm),
            _CollapseButton(collapsed: true, onTap: onToggle),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          logo,
          ...[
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
                    style: context.text.titleSmall?.copyWith(
                      color: cs.onPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelSmall?.copyWith(
                        color: cs.onPrimary.withValues(alpha: 0.6),
                      ),
                    ),
                ],
              ),
            ),
            _CollapseButton(collapsed: false, onTap: onToggle),
          ],
        ],
      ),
    );
  }
}

class _CollapseButton extends StatelessWidget {
  const _CollapseButton({required this.collapsed, required this.onTap});

  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return Tooltip(
      message: collapsed ? 'توسيع الشريط' : 'طيّ الشريط',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: AppIcon(
              // في RTL الشريط على اليمين: طيُّه يدفعه يميناً.
              collapsed
                  ? AppIcons.chevronForwardRtl
                  : AppIcons.chevronBackRtl,
              size: 16,
              color: cs.onPrimary.withValues(alpha: 0.75),
            ),
          ),
        ),
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel({required this.label, required this.collapsed});

  final String label;
  final bool collapsed;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;

    // مطويّاً: خطٌّ فاصل بدل عنوانٍ لا يتّسع له العمود.
    if (collapsed) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        child: Divider(
          height: 1,
          color: cs.onPrimary.withValues(alpha: 0.18),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xs,
      ),
      child: Text(
        label,
        style: context.text.labelSmall?.copyWith(
          color: cs.onPrimary.withValues(alpha: 0.55),
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _SideNavItem extends StatefulWidget {
  const _SideNavItem({
    required this.item,
    required this.active,
    required this.collapsed,
    required this.onTap,
    this.shortcut,
  });

  final AppSideNavItem item;
  final bool active;
  final bool collapsed;
  final String? shortcut;
  final VoidCallback onTap;

  @override
  State<_SideNavItem> createState() => _SideNavItemState();
}

class _SideNavItemState extends State<_SideNavItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: AppMotion.fast,
    value: widget.active ? 1.0 : 0.0,
  );
  late final Animation<double> _t =
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
  bool _hovered = false;

  @override
  void didUpdateWidget(_SideNavItem old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) {
      widget.active ? _ctrl.forward() : _ctrl.reverse();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;

    final tip = [
      widget.item.label,
      if (widget.shortcut != null) '(${widget.shortcut})',
    ].join(' ');

    return Tooltip(
      message: tip,
      // مطويّاً التلميحُ هو الاسمُ الوحيد، فيظهر فوراً؛ وموسَّعاً هو
      // شرحٌ زائد فينتظر.
      waitDuration: Duration(milliseconds: widget.collapsed ? 150 : 600),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (context, _) {
              final fg = Color.lerp(
                cs.onPrimary.withValues(alpha: 0.62),
                cs.onPrimary,
                _t.value,
              )!;
              final bgAlpha = widget.active
                  ? 0.15
                  : _hovered
                      ? 0.08
                      : 0.0;

              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 1.5,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: cs.onPrimary.withValues(alpha: bgAlpha),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: widget.collapsed ? 0 : AppSpacing.md,
                    vertical: 9,
                  ),
                  child: Row(
                    mainAxisAlignment: widget.collapsed
                        ? MainAxisAlignment.center
                        : MainAxisAlignment.start,
                    children: [
                      _IconWithBadge(item: widget.item, color: fg),
                      if (!widget.collapsed) ...[
                        const SizedBox(width: AppSpacing.sm + 2),
                        Expanded(
                          child: Text(
                            widget.item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.bodySmall?.copyWith(
                              color: fg,
                              fontWeight: widget.active
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _IconWithBadge extends StatelessWidget {
  const _IconWithBadge({required this.item, required this.color});

  final AppSideNavItem item;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tk = context.tokens;
    final count = item.badgeCount;
    final showDot = item.showBadge && (count == null || count <= 0);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        AppIcon(item.icon, size: 19, color: color),
        if (count != null && count > 0)
          PositionedDirectional(
            top: -6,
            end: -9,
            child: Container(
              constraints: const BoxConstraints(minWidth: 16),
              height: 16,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: tk.danger,
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
              child: Center(
                child: Text(
                  count > 99 ? '٩٩+' : '$count',
                  style: context.text.labelSmall?.copyWith(
                    color: Colors.white,
                    fontSize: 10,
                    height: 1.1,
                  ),
                ),
              ),
            ),
          )
        else if (showDot)
          PositionedDirectional(
            top: -3,
            end: -3,
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: tk.danger,
                shape: BoxShape.circle,
              ),
            ),
          ),
      ],
    );
  }
}

/// هويّةُ المستخدم أسفل الشريط الجانبي — ومنها الخروج.
///
/// مكانُها في ويندوز أسفلَ شريط التنقّل لا داخلَ شاشة «حسابي»: تلك
/// شاشةٌ من اصطلاح الهاتف، وُضعت لأن الهاتف لا يملك عموداً دائماً.
class AppSideNavIdentity extends StatelessWidget {
  const AppSideNavIdentity({
    required this.name,
    required this.onTap,
    this.caption,
    this.collapsed = false,
    super.key,
  });

  final String name;
  final String? caption;
  final VoidCallback onTap;
  final bool collapsed;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        // العَلَمُ المُمرَّر إرشاديّ؛ والعرضُ المقيس هو الحكم أثناء
        // الحركة — وإلّا رُسمت الهويّةُ موسَّعةً في ستّين بكسلاً.
        final tight = collapsed || box.maxWidth < AppSideNav._tightBelow;
        return _build(context, tight);
      },
    );
  }

  Widget _build(BuildContext context, bool collapsed) {
    final cs = context.colors;

    // مطويّاً الاسمُ مخفيّ فيحمله التلميح؛ وموسَّعاً هو مقروءٌ أمام
    // العين، وتلميحٌ يُكرّره ضجيج.
    final body = MouseRegion(
        cursor: SystemMouseCursors.click,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: collapsed ? AppSpacing.sm : AppSpacing.md,
              vertical: AppSpacing.md,
            ),
            child: Row(
              mainAxisAlignment: collapsed
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.start,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: cs.onPrimary.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: AppIcon(
                      AppIcons.user,
                      size: 15,
                      color: cs.onPrimary,
                    ),
                  ),
                ),
                if (!collapsed) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.labelMedium
                              ?.copyWith(color: cs.onPrimary),
                        ),
                        if (caption != null && caption!.isNotEmpty)
                          Text(
                            caption!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.labelSmall?.copyWith(
                              color: cs.onPrimary.withValues(alpha: 0.6),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );

    // التلميحُ دائماً لا عند الطيّ وحده: الاسمُ الكامل قد يُقصّ في
    // مئتين وعشرين بكسلاً، والتلميحُ هو ما يُظهره كاملاً.
    final full = (caption == null || caption!.isEmpty)
        ? name
        : '$caption: $name';
    return Tooltip(message: full, child: body);
  }
}
