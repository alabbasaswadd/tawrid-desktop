// طيُّ الشريط الجانبي وتوسيعُه — إطاراً إطاراً.
//
// `AnimatedContainer` يُحرّك العرض بين ٢٢٠ و٦٠ بينما يتبدّل تخطيطُ
// البنود فوراً، فتمرّ إطاراتٌ يكون فيها الصفُّ أعرضَ من حاويته. وهذا
// ما لا يكشفه فحصُ الحالة الساكنة.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:tawrid_app/app/theme/app_theme.dart';
import 'package:tawrid_app/shared/ui/ui.dart';

const _items = [
  AppSideNavItem(icon: AppIcons.home, label: 'الرئيسية', branch: 0),
  AppSideNavItem(icon: AppIcons.clipboardList, label: 'الطلبات', branch: 1),
  AppSideNavItem(icon: AppIcons.messageSquare, label: 'الرسائل', branch: 2),
  AppSideNavItem(icon: AppIcons.tag, label: 'العروض', branch: 5, group: 'البيع'),
  AppSideNavItem(
      icon: AppIcons.package, label: 'أدويتي', branch: 3, group: 'المخزون'),
  AppSideNavItem(
      icon: AppIcons.user, label: 'حسابي', branch: 4, group: 'الحساب'),
];

void main() {
  testWidgets('لا فيضَ أثناء الطيّ والتوسيع', (tester) async {
    SharedPreferences.setMockInitialValues({});

    final overflows = <String>[];
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed')) {
        overflows.add(d.exceptionAsString());
      } else {
        prev?.call(d); // ما ليس فيضاً يمضي إلى معالجه الأصلي
      }
    };

    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        theme: AppTheme.light,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Row(
              children: [
                AppSideNav(
                  items: _items,
                  currentIndex: 0,
                  onTap: (_) {},
                  subtitle: 'مستودع جديد',
                  footer: const AppSideNavIdentity(
                    name: 'مستودع جديد',
                    caption: 'الباب',
                    onTap: _noop,
                  ),
                ),
                const Expanded(child: SizedBox()),
              ],
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    // طيّ
    await tester.tap(find.byTooltip('طيّ الشريط'));
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 15));
    }
    final onCollapse = overflows.length;

    // توسيع
    await tester.tap(find.byTooltip('توسيع الشريط'));
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 15));
    }
    await tester.pumpAndSettle();

    FlutterError.onError = prev; // يُستعاد قبل التوقّع
    final total = overflows.length;
    expect(
      total,
      0,
      reason: 'فيضٌ أثناء الحركة — $onCollapse عند الطيّ، $total إجمالاً:\n'
          '${overflows.take(2).join('\n')}',
    );
  });
}

void _noop() {}
