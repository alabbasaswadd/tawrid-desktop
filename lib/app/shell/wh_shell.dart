import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tawrid_app/core/notifications/message_sound.dart';
import 'package:go_router/go_router.dart';
import 'package:tawrid_app/app/router/routes.dart';
import 'package:tawrid_app/repositories/conversation_repository.dart';
import 'package:tawrid_app/repositories/warehouse_profile_repository.dart';
import 'package:tawrid_app/shared/ui/ui.dart';

class WhShell extends ConsumerStatefulWidget {
  const WhShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<WhShell> createState() => _WhShellState();
}

class _WhShellState extends ConsumerState<WhShell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _fade;
  double _slideDir = 0.0;

  static const int _tabCount = 6;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _ctrl.value = 1.0;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _onTap(int i) {
    if (i != widget.navigationShell.currentIndex) {
      _slideDir = i > widget.navigationShell.currentIndex ? -0.06 : 0.06;
      _ctrl.forward(from: 0.0);
    }
    widget.navigationShell.goBranch(
      i,
      initialLocation: i == widget.navigationShell.currentIndex,
    );
  }

  void _onSwipe(DragEndDetails details) {
    final v = details.primaryVelocity ?? 0;
    final cur = widget.navigationShell.currentIndex;
    if (v > 300 && cur < _tabCount - 1) {
      _onTap(cur + 1);
    } else if (v < -300 && cur > 0) {
      _onTap(cur - 1);
    }
  }

  Widget _animatedContent({bool enableSwipe = true}) {
    final content = AnimatedBuilder(
      animation: _ctrl,
      builder: (_, child) => FadeTransition(
        opacity: _fade,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: Offset(_slideDir, 0),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOut)),
          child: child,
        ),
      ),
      child: widget.navigationShell,
    );

    if (!enableSwipe) return content;

    return GestureDetector(
      onHorizontalDragEnd: _onSwipe,
      child: content,
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasUnread =
        (ref.watch(whUnreadConversationsProvider).value ?? 0) > 0;
    final isDesktop = context.isTablet;

    final unread = ref.watch(whUnreadConversationsProvider).value ?? 0;

    // نغمةُ الرسائل تعيش ما عاش الهيكل: القناةُ تصل في كلِّ شاشة،
    // والنغمةُ تنفع حيث لا تُرى المحادثات.
    ref.watch(messageSoundListenerProvider);

    // ترتيبُ العرض لا ترتيبُ الفروع: العروضُ فرعُها ٥ لأنها أُضيفت
    // آخراً، وموضعُها هنا بين الرسائل والمخزون حيث تُطلَب.
    final items = [
      const AppSideNavItem(
          icon: AppIcons.home, label: 'الرئيسية', branch: 0),
      const AppSideNavItem(
          icon: AppIcons.clipboardList, label: 'الطلبات', branch: 1),
      AppSideNavItem(
        icon: AppIcons.messageSquare,
        label: 'الرسائل',
        showBadge: hasUnread,
        badgeCount: unread,
        branch: 2,
      ),
      const AppSideNavItem(
        icon: AppIcons.tag,
        label: 'العروض',
        branch: 5,
        group: 'البيع',
      ),
      const AppSideNavItem(
        icon: AppIcons.package,
        label: 'أدويتي',
        branch: 3,
        group: 'المخزون',
      ),
      const AppSideNavItem(
        icon: AppIcons.user,
        label: 'حسابي',
        branch: 4,
        group: 'الحساب',
      ),
    ];

    return PopScope(
      canPop: widget.navigationShell.currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && widget.navigationShell.currentIndex != 0) _onTap(0);
      },
      child: isDesktop
          ? _DesktopShell(
              sectionCount: items.length,
              onGoSection: _onTap,
              onOpenSettings: () => _onTap(4),
              sideNav: Consumer(
                builder: (context, ref, _) {
                  final me = ref.watch(warehouseMeProvider).value;
                  final collapsed = ref.watch(sideNavCollapsedProvider);
                  return AppSideNav(
                    items: items,
                    currentIndex: widget.navigationShell.currentIndex,
                    onTap: _onTap,
                    subtitle: me?.warehouseName,
                    // اسمُ المستودع في الترويسة أعلاه؛ وتكرارُه هنا
                    // يُهدر الموضعَ الوحيد الذي يقول **من** يُشغّله.
                    footer: AppSideNavIdentity(
                      name: me == null
                          ? 'المدير الفني'
                          : 'الدكتور الصيدلاني '
                              '${me.firstName} ${me.lastName}'.trim(),
                      caption: 'المدير الفني للمستودع',
                      collapsed: collapsed,
                      onTap: () => context.push(TRoutes.whProfile),
                    ),
                  );
                },
              ),
              content: _animatedContent(enableSwipe: false),
            )
          : Scaffold(
              body: _animatedContent(),
              bottomNavigationBar: AppBottomNav(
                currentIndex: widget.navigationShell.currentIndex,
                onTap: _onTap,
                // الترتيبُ هنا هو ترتيبُ الفروع نفسه: الشريطُ السفلي
                // يُمرّر موضعَ البند فرعاً. والعروضُ بندٌ سادس لا
                // اختياريّ — بدونه يدخل مستخدمُ الهاتف فرعاً بلا مخرج.
                items: [
                  const AppBottomNavItem(
                      icon: AppIcons.home, label: 'الرئيسية'),
                  const AppBottomNavItem(
                      icon: AppIcons.clipboardList, label: 'الطلبات'),
                  AppBottomNavItem(
                    icon: AppIcons.messageSquare,
                    label: 'الرسائل',
                    showBadge: hasUnread,
                  ),
                  const AppBottomNavItem(
                      icon: AppIcons.package, label: 'أدويتي'),
                  const AppBottomNavItem(
                      icon: AppIcons.user, label: 'حسابي'),
                  const AppBottomNavItem(
                      icon: AppIcons.tag, label: 'العروض'),
                ],
              ),
            ),
    );
  }
}

/// هيكلُ سطح المكتب: شريطٌ جانبي دائم، ومحتوى، وشريطُ حالةٍ أسفل
/// النافذة — وفوق ذلك كلّه الاختصاراتُ ومضيفُ التوست.
///
/// الترتيبُ مقصود: [AppShortcuts] فوق كل شيء ليلتقط المفتاح أينما كان
/// التركيز، و[AppToastHost] تحته ليرسم التوست فوق المحتوى والشريط
/// الجانبي معاً.
class _DesktopShell extends StatelessWidget {
  const _DesktopShell({
    required this.sideNav,
    required this.content,
    required this.sectionCount,
    required this.onGoSection,
    required this.onOpenSettings,
  });

  final Widget sideNav;
  final Widget content;
  final int sectionCount;
  final ValueChanged<int> onGoSection;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return AppShortcuts(
      sectionCount: sectionCount,
      onGoSection: onGoSection,
      onOpenSettings: onOpenSettings,
      child: AppToastHost(
        child: Scaffold(
          body: Column(
            children: [
              Expanded(
                child: Row(
                  // RTL: أول عنصر يظهر على اليمين — الشريط الجانبي
                  // يميناً والمحتوى يساراً.
                  children: [
                    sideNav,
                    Expanded(child: content),
                  ],
                ),
              ),
              const AppStatusBar(),
            ],
          ),
        ),
      ),
    );
  }
}
