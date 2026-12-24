// لوحُ طلبات التسعير بعد ترحيله (المرحلة ٤):
// جدولٌ يُفرَز ويقول حالتَك من كل طلب، بدل بطاقاتٍ مكدّسة.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tawrid_app/app/theme/app_theme.dart';
import 'package:tawrid_app/features/wh_tenders/wh_tenders_page.dart';
import 'package:tawrid_app/models/enums.dart';
import 'package:tawrid_app/models/tender_models.dart';
import 'package:tawrid_app/repositories/tender_repository.dart';
import 'package:tawrid_app/shared/ui/ui.dart';

final _soon = DateTime.now().add(const Duration(hours: 10));
final _later = DateTime.now().add(const Duration(days: 9));

TenderSummary _tender(
  String id,
  String title,
  DateTime expires, {
  int items = 5,
  int offers = 2,
}) =>
    TenderSummary(
      id: id,
      tenderNumber: 'RQ-$id',
      title: title,
      status: TenderStatus.open,
      itemCount: items,
      offerCount: offers,
      expiresAt: expires,
      createdOn: DateTime(2026, 12, 1),
      isExpired: false,
      tenantGovernorate: 'دمشق',
      tenantCity: 'المزّة',
    );

class _FakeTenders implements TenderRepository {
  int calls = 0;

  @override
  Future<List<TenderSummary>> getOpenTenders({
    int limit = 20,
    int offset = 0,
  }) async {
    calls++;
    return [
      _tender('t1', 'أدوية القلب', _later),
      _tender('t2', 'مضادات حيوية', _soon),
    ];
  }

  @override
  Future<List<MyTenderOfferSummary>> getMyOffers({
    int limit = 20,
    int offset = 0,
  }) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

Future<void> _pump(
  WidgetTester tester, {
  _FakeTenders? repo,
  Size size = const Size(1400, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      tenderRepositoryProvider.overrideWithValue(repo ?? _FakeTenders()),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: AppShortcuts(
          sectionCount: 6,
          onGoSection: (_) {},
          child: const WhTendersPage(),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('شريطُ أوامرٍ بدل شريط الهاتف', (tester) async {
    await _pump(tester);

    expect(find.byType(AppCommandBar), findsOneWidget);
    expect(find.byType(InnerTopBar), findsNothing);
    expect(find.text('طلبات التسعير'), findsOneWidget);
  });

  testWidgets('جدولٌ بأعمدته وحالتُك من كل طلب', (tester) async {
    await _pump(tester);

    expect(find.byType(AppDataTable<Object>), findsNothing,
        reason: 'الجدولُ مُعام بنوع اللوح الداخلي');
    for (final h in ['الطلب', 'الأصناف', 'العروض', 'يُغلق', 'حالتك']) {
      expect(find.text(h), findsOneWidget, reason: 'عمود $h');
    }

    expect(find.text('أدوية القلب'), findsOneWidget);
    // لم يُقدَّم عرضٌ على أيٍّ منهما.
    expect(find.text('بانتظار ردّك'), findsNWidgets(2));
  });

  testWidgets('الفرزُ بالنقر على ترويسة العمود', (tester) async {
    await _pump(tester);

    double topOf(String t) => tester.getTopLeft(find.text(t)).dy;

    // الترتيبُ الأوّلي بتاريخ الإغلاق: الأقربُ أولاً.
    expect(topOf('مضادات حيوية'), lessThan(topOf('أدوية القلب')));

    await tester.tap(find.text('الطلب'));
    await tester.pumpAndSettle();
    final ascending = topOf('أدوية القلب') < topOf('مضادات حيوية');

    await tester.tap(find.text('الطلب'));
    await tester.pumpAndSettle();
    expect(topOf('أدوية القلب') < topOf('مضادات حيوية'), isNot(ascending));
  });

  testWidgets('الشريحةُ تُصفّي', (tester) async {
    await _pump(tester);

    await tester.tap(find.widgetWithText(AppFilterChip, 'قدّمت عرضاً'));
    await tester.pumpAndSettle();

    expect(find.text('لم تقدّم أي عرض سعر بعد'), findsOneWidget);
    expect(find.text('أدوية القلب'), findsNothing);
  });

  testWidgets('F5 يُعيد الجلب', (tester) async {
    final repo = _FakeTenders();
    await _pump(tester, repo: repo);
    expect(repo.calls, 1);

    await tester.sendKeyEvent(LogicalKeyboardKey.f5);
    await tester.pumpAndSettle();
    expect(repo.calls, 2);
  });
}
