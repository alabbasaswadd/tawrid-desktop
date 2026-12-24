// شاشة «عروضي» بعد ترحيلها (المرحلة ٤):
// شريطُ أوامر بزرٍّ أساسيّ بدل الزرّ الطافي، وجدولٌ يُفرَز بدل شبكةِ بطاقات.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tawrid_app/app/theme/app_theme.dart';
import 'package:tawrid_app/features/wh_offers/wh_offers_page.dart';
import 'package:tawrid_app/models/enums.dart';
import 'package:tawrid_app/models/sales_offer_models.dart';
import 'package:tawrid_app/models/warehouse_auth_models.dart';
import 'package:tawrid_app/repositories/sales_offer_repository.dart';
import 'package:tawrid_app/repositories/warehouse_profile_repository.dart';
import 'package:tawrid_app/shared/ui/ui.dart';

SalesOfferSummary _offer(
  String id,
  String title,
  SalesOfferStatus status, {
  SalesOfferKind kind = SalesOfferKind.timeLimited,
  DateTime? expires,
  int items = 4,
}) =>
    SalesOfferSummary(
      id: id,
      title: title,
      status: status,
      warehouseName: 'مستودعي',
      currency: 'SYP',
      targetRegions: const [],
      itemCount: items,
      itemNames: const ['أموكسيسيلين', 'باراسيتامول'],
      startsAt: DateTime(2026, 12, 1),
      expiresAt: expires,
      kind: kind,
      createdOn: DateTime(2026, 12, 1),
    );

final _rows = [
  _offer('f1', 'حزمة المضادات', SalesOfferStatus.active,
      expires: DateTime(2027, 3, 1)),
  _offer('f2', 'نشرة الأسعار', SalesOfferStatus.active,
      kind: SalesOfferKind.standing),
  _offer('f3', 'عرض الشتاء', SalesOfferStatus.draft,
      expires: DateTime(2027, 2, 1)),
];

class _FakeOffers implements SalesOfferRepository {
  _FakeOffers(this.rows);
  final List<SalesOfferSummary> rows;
  int calls = 0;

  @override
  Future<List<SalesOfferSummary>> getMyOffers({
    SalesOfferStatus? status,
    int limit = 20,
    int offset = 0,
  }) async {
    calls++;
    return rows;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

Future<void> _pump(
  WidgetTester tester, {
  required _FakeOffers repo,
  Size size = const Size(1500, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      salesOfferRepositoryProvider.overrideWithValue(repo),
      warehouseMeProvider
          .overrideWith((ref) => Completer<WarehouseMe>().future),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: AppShortcuts(
          sectionCount: 5,
          onGoSection: (_) {},
          child: const WhOffersPage(),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('الزرُّ الطافي صار زرّاً أساسياً في شريط الأوامر',
      (tester) async {
    await _pump(tester, repo: _FakeOffers(_rows));

    expect(find.byType(AppCommandBar), findsOneWidget);
    expect(find.text('عرض جديد'), findsOneWidget);
    // اصطلاحُ الهاتف رحل.
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.byType(InnerTopBar), findsNothing);
  });

  testWidgets('جدولٌ بأعمدته', (tester) async {
    await _pump(tester, repo: _FakeOffers(_rows));

    expect(find.byType(AppDataTable<SalesOfferSummary>), findsOneWidget);
    for (final h in ['العرض', 'النوع', 'الأصناف', 'ينتهي', 'الحالة']) {
      expect(find.text(h), findsOneWidget, reason: 'عمود $h');
    }
    expect(find.text('حزمة المضادات'), findsOneWidget);
    // العرضُ الثابت بلا تاريخ انتهاء.
    expect(find.text('ثابت'), findsWidgets);
  });

  testWidgets('الفرزُ بالنقر على ترويسة العمود', (tester) async {
    await _pump(tester, repo: _FakeOffers(_rows));

    double topOf(String t) => tester.getTopLeft(find.text(t)).dy;

    await tester.tap(find.text('العرض'));
    await tester.pumpAndSettle();
    final ascFirst = topOf('حزمة المضادات') < topOf('نشرة الأسعار');

    await tester.tap(find.text('العرض'));
    await tester.pumpAndSettle();
    final descFirst = topOf('حزمة المضادات') < topOf('نشرة الأسعار');

    expect(ascFirst, isNot(descFirst), reason: 'النقرة الثانية تعكس');
  });

  testWidgets('شرائحُ الحالة تُصفّي', (tester) async {
    await _pump(tester, repo: _FakeOffers(_rows));

    expect(find.text('عرض الشتاء'), findsOneWidget);

    // الشريحةُ بعينها: «مسودة» تظهر أيضاً شارةَ حالةٍ في الصفّ.
    await tester.tap(find.widgetWithText(AppFilterChip, 'مسودة'));
    await tester.pumpAndSettle();

    expect(find.text('عرض الشتاء'), findsOneWidget);
    expect(find.text('حزمة المضادات'), findsNothing);
  });

  testWidgets('F5 يُعيد الجلب', (tester) async {
    final repo = _FakeOffers(_rows);
    await _pump(tester, repo: repo);
    expect(repo.calls, 1);

    await tester.sendKeyEvent(LogicalKeyboardKey.f5);
    await tester.pumpAndSettle();

    expect(repo.calls, 2);
  });
}
