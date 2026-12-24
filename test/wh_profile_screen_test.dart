// الملفّ الشخصي بعد إعادة تصميمه.
//
// ما تغيّر جوهرياً: وضعُ التحرير سقط، وزرّا الحفظ المنفصلان صارا
// واحداً يستيقظ متى تغيّر شيء — فلا يُحفَظ نصفُ التغيير ويُنسى نصفُه.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tawrid_app/app/theme/app_theme.dart';
import 'package:tawrid_app/features/wh_more/wh_profile_page.dart';
import 'package:tawrid_app/models/enums.dart';
import 'package:tawrid_app/models/geo_models.dart';
import 'package:tawrid_app/models/warehouse_auth_models.dart';
import 'package:tawrid_app/repositories/geo_repository.dart';
import 'package:tawrid_app/repositories/warehouse_profile_repository.dart';
import 'package:tawrid_app/repositories/warehouse_service_area_repository.dart';
import 'package:tawrid_app/shared/ui/ui.dart';

WarehouseMe _me() => WarehouseMe(
      warehouseUserId: 'u1',
      warehouseId: 'w1',
      firstName: 'ابراهيم',
      lastName: 'العلي',
      userName: 'ibrahim',
      email: 'i@x.sy',
      phone: '0991111111',
      role: WarehouseUserRole.admin,
      warehouseName: 'مستودع ابو ماجد',
      warehouseCode: 'W-77',
      city: 'إدلب',
      governorate: 'إدلب',
    );

final _govs = [
  Governorate(id: 'g1', name: 'إدلب', cities: [
    City(id: 'c1', name: 'إدلب'),
    City(id: 'c2', name: 'سراقب'),
  ]),
  Governorate(id: 'g2', name: 'حلب', cities: [City(id: 'c3', name: 'حلب')]),
];

class _FakeProfile implements WarehouseProfileRepository {
  @override
  Future<WarehouseMe> getMe() async => _me();

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _FakeGeo implements GeoRepository {
  @override
  Future<List<Governorate>> getGovernorates() async => _govs;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _FakeAreas implements WarehouseServiceAreaRepository {
  List<String> saved = [];
  int saves = 0;

  @override
  Future<List<String>> getMyServiceAreas() async => ['c1'];

  @override
  Future<void> setServiceAreas(List<String> ids) async {
    saves++;
    saved = ids;
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Future<_FakeAreas> _pump(
  WidgetTester tester, {
  Size size = const Size(1400, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final areas = _FakeAreas();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      warehouseProfileRepositoryProvider.overrideWithValue(_FakeProfile()),
      geoRepositoryProvider.overrideWithValue(_FakeGeo()),
      warehouseServiceAreaRepositoryProvider.overrideWithValue(areas),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: AppShortcuts(
          sectionCount: 6,
          onGoSection: (_) {},
          child: const WhProfilePage(),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return areas;
}

/// مربّعُ اختيار محافظةٍ بعينها.
Finder _govCheckbox(String name) => find.descendant(
      of: find.ancestor(
        of: find.text(name),
        matching: find.byType(ExpansionTile),
      ),
      matching: find.byType(Checkbox),
    );

void main() {
  testWidgets('شريطُ أوامرٍ بلا شريطٍ أسفل الشاشة ولا وضعِ تحرير',
      (tester) async {
    await _pump(tester);

    expect(find.byType(AppCommandBar), findsOneWidget);
    expect(find.text('حفظ التغييرات'), findsOneWidget);
    // اصطلاحُ الهاتف رحل.
    expect(find.text('تعديل'), findsNothing);
    expect(find.text('حفظ البيانات'), findsNothing);
  });

  testWidgets('الحفظُ نائمٌ ما لم يتغيّر شيء', (tester) async {
    await _pump(tester);

    final btn = tester.widget<AppToolbarButton>(
      find.widgetWithText(AppToolbarButton, 'حفظ التغييرات'),
    );
    expect(btn.onPressed, isNull, reason: 'لا تغييرات بعد');
    expect(find.text('تغييراتٌ لم تُحفظ'), findsNothing);
  });

  testWidgets('تعديلُ الهاتف يوقظ الحفظ ويُظهر شارة التغيير',
      (tester) async {
    await _pump(tester);

    await tester.enterText(find.byType(TextFormField).first, '0992222222');
    await tester.pumpAndSettle();

    final btn = tester.widget<AppToolbarButton>(
      find.widgetWithText(AppToolbarButton, 'حفظ التغييرات'),
    );
    expect(btn.onPressed, isNotNull);
    expect(find.text('تغييراتٌ لم تُحفظ'), findsOneWidget);
  });

  testWidgets('تغييرُ المناطق وحده يوقظ الحفظ', (tester) async {
    await _pump(tester);

    // مربّعُ «حلب» لا نصُّها: النصُّ يفتح المحافظةَ على مدنها،
    // والمربّعُ هو ما يختارها.
    await tester.tap(_govCheckbox('حلب'));
    await tester.pumpAndSettle();

    expect(find.text('تغييراتٌ لم تُحفظ'), findsOneWidget);
  });

  testWidgets('Ctrl+S يحفظ المناطق المتغيّرة', (tester) async {
    final areas = await _pump(tester);
    expect(areas.saves, 0);

    await tester.tap(_govCheckbox('حلب'));
    await tester.pumpAndSettle();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
    await tester.pumpAndSettle();

    expect(areas.saves, 1);
    expect(areas.saved, contains('c3'));
  });

  testWidgets('عريضاً: عمودان', (tester) async {
    await _pump(tester);

    final accountX = tester.getTopLeft(find.text('بيانات الحساب')).dx;
    final areasX = tester.getTopLeft(find.text('مناطق التغطية')).dx;

    // RTL: بياناتُ الحساب في بداية القراءة — أبعدُ يميناً.
    expect(accountX, greaterThan(areasX));
  });
}
