// شاشة الطلبات الواردة بعد ترحيلها (المرحلة ٤):
// جدولٌ يُفرَز، وتبويباتٌ تُصفّي، وتقسيمٌ يفتح التفاصيل بجانب القائمة.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tawrid_app/app/theme/app_theme.dart';
import 'package:tawrid_app/features/wh_orders/wh_orders_page.dart';
import 'package:tawrid_app/models/enums.dart';
import 'package:tawrid_app/models/supply_order_models.dart';
import 'package:tawrid_app/models/warehouse_auth_models.dart';
import 'package:tawrid_app/repositories/supply_order_repository.dart';
import 'package:tawrid_app/repositories/warehouse_profile_repository.dart';
import 'package:tawrid_app/shared/ui/ui.dart';

SupplyOrderSummary _order(
  String id,
  String number,
  SupplyOrderStatus status,
  String pharmacy, {
  double? total,
  int items = 3,
}) =>
    SupplyOrderSummary(
      id: id,
      orderNumber: number,
      status: status,
      warehouseName: 'مستودعي',
      warehouseCity: 'دمشق',
      itemCount: items,
      createdOn: DateTime(2026, 12, 20),
      invoiceCreated: false,
      totalAmount: total,
      pharmacyName: pharmacy,
      pharmacyCity: 'المزّة',
    );

final _orders = [
  _order('o1', 'TW-1001', SupplyOrderStatus.pending, 'صيدلية النور',
      total: 480000),
  _order('o2', 'TW-1002', SupplyOrderStatus.pending, 'صيدلية الشام',
      total: 120000),
  _order('o3', 'TW-1003', SupplyOrderStatus.confirmed, 'صيدلية اليرموك',
      total: 95000),
  _order('o4', 'TW-1004', SupplyOrderStatus.completed, 'صيدلية الأمل'),
];

/// طلبيةٌ بحالةٍ وتاريخٍ مُعطَيَين — لاختبار الترتيب.
SupplyOrderSummary _at(
  String number,
  SupplyOrderStatus status,
  DateTime createdOn,
) =>
    SupplyOrderSummary(
      id: number,
      orderNumber: number,
      status: status,
      warehouseName: 'مستودعي',
      warehouseCity: 'دمشق',
      itemCount: 1,
      createdOn: createdOn,
      invoiceCreated: false,
      totalAmount: 1000,
      pharmacyName: 'صيدلية',
      pharmacyCity: 'المزّة',
    );

/// مستودعٌ وهميّ — `noSuchMethod` يكفي ما لا تمسّه الشاشة.
class _FakeRepo implements SupplyOrderRepository {
  _FakeRepo(this.rows);
  final List<SupplyOrderSummary> rows;
  int calls = 0;

  @override
  Future<List<SupplyOrderSummary>> getWarehouseOrders({
    SupplyOrderStatus? status,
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
  required _FakeRepo repo,
  Size size = const Size(1500, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      supplyOrderRepositoryProvider.overrideWithValue(repo),
      // لا يكتمل أبداً: الشاشة تقرأ `.value` وحده، فتبقى null بلا
      // نداءِ شبكةٍ ولا خطأٍ معلَّق.
      warehouseMeProvider
          .overrideWith((ref) => Completer<WarehouseMe>().future),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      // الهيكلُ هو من يربط `F5` وأخواتها؛ والشاشةُ تُعلن ما تستجيب
      // له وحده. فبلا `AppShortcuts` فوقها لا مفاتيحَ أصلاً — وهذا
      // ما يحيط بها في التطبيق.
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: AppShortcuts(
          sectionCount: 5,
          onGoSection: (_) {},
          child: const WhOrdersPage(),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('شريطُ أوامرٍ بمسارٍ لا زرَّ رجوعٍ دائري', (tester) async {
    await _pump(tester, repo: _FakeRepo(_orders));

    expect(find.byType(AppCommandBar), findsOneWidget);
    expect(find.text('الطلبات الواردة'), findsOneWidget);
    // الشريطُ القديم رحل.
    expect(find.byType(InnerTopBar), findsNothing);
  });

  testWidgets('جدولٌ بأعمدته لا شبكةُ بطاقات', (tester) async {
    await _pump(tester, repo: _FakeRepo(_orders));

    expect(find.byType(AppDataTable<SupplyOrderSummary>), findsOneWidget);
    for (final h in ['رقم الطلبية', 'الصيدلية', 'الأصناف', 'الإجمالي']) {
      expect(find.text(h), findsOneWidget, reason: 'عمود $h');
    }
    // الافتراضيُّ «الكل»: كلُّها حاضرةٌ إلا المكتملة.
    expect(find.text('TW-1001'), findsOneWidget);
    expect(find.text('TW-1003'), findsOneWidget);
    expect(find.text('TW-1004'), findsNothing, reason: 'المكتملةُ مخفيّة');
  });

  testWidgets('التبويب يُصفّي الصفوف', (tester) async {
    await _pump(tester, repo: _FakeRepo(_orders));

    await tester.tap(find.text('المؤكدة'));
    await tester.pumpAndSettle();

    expect(find.text('TW-1003'), findsOneWidget);
    expect(find.text('TW-1001'), findsNothing);
  });

  testWidgets('اللوحُ يبدأ بنائبٍ ثم يُفتح بنقرتين بجانب القائمة',
      (tester) async {
    await _pump(tester, repo: _FakeRepo(_orders));

    expect(find.text('اختر طلباً لعرض تفاصيله'), findsOneWidget);

    await tester.tap(find.text('TW-1001'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('TW-1001'));
    await tester.pump();

    // القائمةُ باقية — وهذا هو مقصد التقسيم كلّه.
    expect(find.text('TW-1002'), findsOneWidget);
    expect(find.text('اختر طلباً لعرض تفاصيله'), findsNothing);
  });

  testWidgets('F5 يُعيد الجلب', (tester) async {
    final repo = _FakeRepo(_orders);
    await _pump(tester, repo: repo);
    expect(repo.calls, 1);

    await tester.sendKeyEvent(LogicalKeyboardKey.f5);
    await tester.pumpAndSettle();

    expect(repo.calls, 2);
  });

  testWidgets('ضيّقاً: لا لوحَ تفاصيل', (tester) async {
    await _pump(tester, repo: _FakeRepo(_orders), size: const Size(900, 800));

    expect(find.text('اختر طلباً لعرض تفاصيله'), findsNothing);
    expect(find.text('TW-1001'), findsOneWidget);
  });

  // ── «الكل» وترتيبُ الخدمة ─────────────────────────────────────────
  testWidgets('«الكل» هو الافتراضي', (tester) async {
    await _pump(tester, repo: _FakeRepo(_orders));

    final chip = tester.widget<AppFilterChip>(
      find.widgetWithText(AppFilterChip, 'الكل'),
    );
    expect(chip.selected, isTrue);
  });

  testWidgets('«الكل» يُخفي المكتملةَ وحدها', (tester) async {
    final rows = [
      _at('OP', SupplyOrderStatus.pending, DateTime(2026, 12, 20)),
      _at('OS', SupplyOrderStatus.shipped, DateTime(2026, 12, 20)),
      _at('OD', SupplyOrderStatus.delivered, DateTime(2026, 12, 20)),
      _at('OX', SupplyOrderStatus.cancelled, DateTime(2026, 12, 20)),
      _at('OC', SupplyOrderStatus.completed, DateTime(2026, 12, 20)),
    ];
    await _pump(tester, repo: _FakeRepo(rows));

    // الملغاةُ خبرٌ يُرى، والمسلَّمةُ تنتظر إغلاقاً — تبقيان.
    for (final n in ['OP', 'OS', 'OD', 'OX']) {
      expect(find.text(n), findsOneWidget, reason: n);
    }
    expect(find.text('OC'), findsNothing, reason: 'المكتملةُ وحدها تُخفى');
  });

  testWidgets('ما يحتاج خدمةً يتصدّر', (tester) async {
    // أرقامٌ لا تشبه أسماءَ الحالات: «مشحونة» رقماً تصطدم بـ«مشحونة»
    // شارةً في العمود نفسه.
    //
    // وتواريخُ معكوسةٌ عمداً: لو كان الترتيبُ بالتاريخ وحده لجاءت
    // الملغاةُ أوّلاً والمعلَّقةُ آخراً.
    final rows = [
      _at('N6', SupplyOrderStatus.cancelled, DateTime(2026, 12, 24)),
      _at('N5', SupplyOrderStatus.delivered, DateTime(2026, 12, 23)),
      _at('N4', SupplyOrderStatus.shipped, DateTime(2026, 12, 22)),
      _at('N3', SupplyOrderStatus.processing, DateTime(2026, 12, 21)),
      _at('N2', SupplyOrderStatus.confirmed, DateTime(2026, 12, 20)),
      _at('N1', SupplyOrderStatus.pending, DateTime(2026, 12, 19)),
    ];
    await _pump(tester, repo: _FakeRepo(rows));

    final order = ['N1', 'N2', 'N3', 'N4', 'N5', 'N6'];
    final ys = [for (final n in order) tester.getTopLeft(find.text(n)).dy];

    for (var i = 1; i < ys.length; i++) {
      expect(ys[i], greaterThan(ys[i - 1]),
          reason: '${order[i]} يجب أن تلي ${order[i - 1]}');
    }
  });

  testWidgets('داخل الحالة الواحدة: الأحدثُ أوّلاً', (tester) async {
    final rows = [
      _at('OLD', SupplyOrderStatus.pending, DateTime(2026, 12, 18)),
      _at('NEW', SupplyOrderStatus.pending, DateTime(2026, 12, 24)),
    ];
    await _pump(tester, repo: _FakeRepo(rows));

    expect(tester.getTopLeft(find.text('NEW')).dy,
        lessThan(tester.getTopLeft(find.text('OLD')).dy));
  });

  testWidgets('تبويبُ حالةٍ بعينها ما يزال يُصفّي', (tester) async {
    await _pump(tester, repo: _FakeRepo(_orders));

    await tester.tap(find.text('الجديدة'));
    await tester.pumpAndSettle();

    expect(find.text('TW-1001'), findsOneWidget);
    expect(find.text('TW-1003'), findsNothing);
  });
}
