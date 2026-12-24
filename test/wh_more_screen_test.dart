// «حسابي» بعد إعادة تصميمها لسطح المكتب.
//
// ما يُختبَر: أن اصطلاحات الهاتف رحلت فعلاً — شريطُ Material،
// والصفوفُ المجرّدة، وزرُّ الخروج العريض — وأن ما حلّ محلّها يقول
// ما كانت تسكت عنه.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tawrid_app/app/theme/app_theme.dart';
import 'package:tawrid_app/features/wh_more/wh_more_page.dart';
import 'package:tawrid_app/models/enums.dart';
import 'package:tawrid_app/models/warehouse_auth_models.dart';
import 'package:tawrid_app/repositories/warehouse_profile_repository.dart';
import 'package:tawrid_app/shared/ui/ui.dart';

WarehouseMe _me({WarehouseUserRole role = WarehouseUserRole.admin}) =>
    WarehouseMe(
      warehouseUserId: 'u1',
      warehouseId: 'w1',
      firstName: 'ابراهيم',
      lastName: 'الديري',
      userName: 'ibrahim',
      email: 'i@x.sy',
      phone: '0991111111',
      role: role,
      warehouseName: 'مستودع ابو ماجد',
      warehouseCode: 'WH706350',
      city: 'إدلب',
      governorate: 'إدلب',
    );

Future<void> _pump(
  WidgetTester tester, {
  WarehouseUserRole role = WarehouseUserRole.admin,
  Size size = const Size(1400, 1000),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      warehouseMeProvider.overrideWith((ref) async => _me(role: role)),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: AppShortcuts(
          sectionCount: 6,
          onGoSection: (_) {},
          child: const WhMorePage(),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('شريطُ أوامرٍ بدل شريط Material', (tester) async {
    await _pump(tester);

    expect(find.byType(AppCommandBar), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
    expect(find.text('حسابي'), findsOneWidget);
  });

  testWidgets('الخروجُ في الشريط لا زرّاً عريضاً في أسفل القائمة',
      (tester) async {
    await _pump(tester);

    // لم يعد نصّاً في الجسم: صار إجراءً في الشريط يحمله تلميحُه.
    expect(find.text('تسجيل الخروج'), findsNothing);
    expect(
      find.byWidgetPredicate((w) =>
          w is Tooltip && (w.message ?? '').contains('تسجيل الخروج')),
      findsOneWidget,
    );
  });

  testWidgets('كلُّ بندٍ يقول ما خلفه', (tester) async {
    await _pump(tester);

    // كانت عناوينَ مجرّدة لا تُنبئ بشيء.
    expect(find.text('إعدادات الطلبيات'), findsOneWidget);
    expect(find.text('أدنى مبلغٍ تقبله في الطلبية الواحدة.'), findsOneWidget);

    expect(find.text('إعلانات الخصم'), findsOneWidget);
    expect(find.text('ما تراه الصيدليةُ في شريط إعلاناتها.'), findsOneWidget);
  });

  testWidgets('الهويّةُ تُظهر الرمزَ والمديرَ بلا فتح الملف',
      (tester) async {
    await _pump(tester);

    expect(find.text('WH706350'), findsOneWidget);
    expect(find.text('ابراهيم الديري'), findsOneWidget);
    expect(find.text('إدلب — إدلب'), findsOneWidget);
    expect(find.text('موثّق'), findsOneWidget);
  });

  testWidgets('المديرُ يرى «موظفو المستودع»', (tester) async {
    await _pump(tester);
    expect(find.text('موظفو المستودع'), findsOneWidget);
  });

  testWidgets('الموظّفُ لا يراها', (tester) async {
    // الخادمُ يفرضها بسياسة Warehouse.Admin، فإظهارُها للموظّف
    // إرسالٌ إلى 403 — بابٌ يُفتح على جدار.
    //
    // وشجرتان في اختبارٍ واحد لا تصلحان هنا: النطاقُ الثاني يُركَّب
    // فوق الأول فيبقى ما خزّنه الأول.
    await _pump(tester, role: WarehouseUserRole.staff);
    expect(find.text('موظفو المستودع'), findsNothing);
  });

  testWidgets('عريضاً: عمودان', (tester) async {
    await _pump(tester);

    final identityX = tester.getTopLeft(find.text('المستودع')).dx;
    final settingsX = tester.getTopLeft(find.text('الإعدادات')).dx;

    // RTL: الهويّةُ في بداية القراءة — أبعدُ يميناً.
    expect(identityX, greaterThan(settingsX));
  });

  testWidgets('ضيّقاً: عمودٌ واحد', (tester) async {
    await _pump(tester, size: const Size(700, 1200));

    final identityY = tester.getTopLeft(find.text('المستودع')).dy;
    final settingsY = tester.getTopLeft(find.text('الإعدادات')).dy;

    expect(identityY, lessThan(settingsY));
  });

  // الشاشةُ شبكةٌ من البطاقات، وكلُّ بطاقةٍ فيها صفٌّ بعنوانٍ ووصف.
  for (final w in <double>[700, 900, 1200, 1920]) {
    testWidgets('لا فيضَ عند ${w.toInt()} بكسل', (tester) async {
      final overflows = <String>[];
      final prev = FlutterError.onError;
      FlutterError.onError = (d) {
        if (d.exceptionAsString().contains('overflowed')) {
          overflows.add(d.exceptionAsString());
        } else {
          prev?.call(d);
        }
      };

      await _pump(tester, size: Size(w, 1200));

      FlutterError.onError = prev;
      expect(overflows, isEmpty, reason: overflows.take(2).join(' | '));
    });
  }
}
