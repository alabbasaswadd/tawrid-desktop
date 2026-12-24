// تفاصيل الطلبية بعد إعادة تصميمها.
//
// الأصنافُ صارت جدولاً مرقَّماً بعمودٍ لكلِّ رقم — بدل بطاقاتٍ يجمع
// كلٌّ منها الكميةَ والبونصَ في جملة. و«مسار الطلب» رحل.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tawrid_app/app/theme/app_theme.dart';
import 'package:tawrid_app/features/wh_orders/wh_order_detail_page.dart';
import 'package:tawrid_app/models/enums.dart';
import 'package:tawrid_app/models/supply_order_models.dart';
import 'package:tawrid_app/repositories/supply_order_repository.dart';
import 'package:tawrid_app/shared/ui/ui.dart';

SupplyOrderItem _item(
  String name, {
  double qty = 10,
  double? price = 1200,
  double free = 0,
  double? bonusPct,
  String? maker,
}) =>
    SupplyOrderItem(
      id: name,
      medicineName: name,
      manufacturerName: maker,
      quantity: qty,
      unit: 'عبوة',
      agreedUnitPrice: price,
      bonusPercentage: bonusPct,
      freeQuantity: free,
    );

SupplyOrderDetail _detail({
  List<SupplyOrderItem>? items,
  String? notes,
}) =>
    SupplyOrderDetail(
      id: 'o1',
      orderNumber: 'SO-20261225-0001',
      status: SupplyOrderStatus.pending,
      supplyWarehouseId: 'w1',
      warehouseName: 'مستودعي',
      warehousePhone: '0991',
      warehouseCity: 'دمشق',
      warehouseGovernorate: 'دمشق',
      notes: notes,
      currency: 'SYP',
      invoiceCreated: false,
      createdOn: DateTime(2026, 12, 24, 10),
      items: items ??
          [
            // أسعارٌ لا تلتبس بأرقام الصفوف: «١٫٥» بالليرة تُقرَّب
            // إلى «2» فتزاحم ترقيمَ الصفّ الثاني.
            _item('أموكسيل ٥٠٠', qty: 10, price: 1200, free: 2,
                maker: 'الفارابي'),
            _item('سيفاكلور', qty: 7, price: 3400),
            _item('بانادول', qty: 20, price: 560, bonusPct: 15),
          ],
      pharmacyTenantId: 't1',
      pharmacyName: 'صيدلية النور',
      pharmacyCity: 'إدلب',
      pharmacyAddress: 'شارع الثورة',
    );

class _FakeRepo implements SupplyOrderRepository {
  _FakeRepo(this.detail);
  final SupplyOrderDetail detail;

  @override
  Future<SupplyOrderDetail> getWarehouseOrderById(String id) async => detail;

  @override
  Future<List<StatusHistoryItem>> getWarehouseOrderHistory(
          String id) async =>
      [];

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Future<void> _pump(
  WidgetTester tester, {
  SupplyOrderDetail? detail,
  Size size = const Size(1400, 1000),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      supplyOrderRepositoryProvider
          .overrideWithValue(_FakeRepo(detail ?? _detail())),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: AppShortcuts(
          sectionCount: 6,
          onGoSection: (_) {},
          child: const WhOrderDetailPage(orderId: 'o1'),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('«مسار الطلب» حُذف', (tester) async {
    await _pump(tester);
    expect(find.text('مسار الطلب'), findsNothing);
  });

  testWidgets('الأصنافُ مرقَّمةٌ ١ ٢ ٣', (tester) async {
    await _pump(tester);

    // رأسُ عمود الترقيم، ثم رقمٌ لكلِّ صنف.
    expect(find.text('#'), findsOneWidget);
    for (final n in ['1', '2', '3']) {
      expect(find.text(n), findsOneWidget, reason: 'الرقم $n');
    }
  });

  testWidgets('عمودان للمطلوب والبونص', (tester) async {
    await _pump(tester);

    expect(find.text('المطلوب'), findsOneWidget);
    expect(find.text('البونص'), findsOneWidget);
    expect(find.text('سعر الوحدة'), findsOneWidget);
    expect(find.text('الإجمالي'), findsWidgets);

    // الكمياتُ بوحدتها.
    expect(find.text('10 عبوة'), findsOneWidget);
    expect(find.text('7 عبوة'), findsOneWidget);
    expect(find.text('20 عبوة'), findsOneWidget);
  });

  testWidgets('البونصُ المجمَّد يُعرَض كما هو', (tester) async {
    await _pump(tester);

    // أموكسيل: مجانيّتان مجمَّدتان من الخادم.
    expect(find.text('+2'), findsOneWidget);
  });

  testWidgets('البونصُ بالنسبة يُحسَب حين لا مجمَّد', (tester) async {
    await _pump(tester);

    // بانادول: ٢٠ عبوة ببونص ١٥٪ = ثلاث عبوات.
    expect(find.text('+3'), findsOneWidget);
    // والمجموعُ خمسٌ — المجمَّدةُ والمحسوبةُ معاً.
    expect(find.text('5 عبوة'), findsOneWidget);
  });

  testWidgets('بلا بونصٍ شرطةٌ لا فراغ', (tester) async {
    // الفراغُ يُقرأ «لم يُحسَب»، والشرطةُ تقول «لا بونصَ هنا».
    await _pump(tester, detail: _detail(items: [_item('سيفاكلور')]));
    expect(find.text('—'), findsOneWidget);
  });

  testWidgets('الصانعُ تحت اسم الصنف', (tester) async {
    await _pump(tester);
    expect(find.text('الفارابي'), findsOneWidget);
  });

  testWidgets('شريطُ التعريف يحمل الصيدلية والعنوان', (tester) async {
    await _pump(tester);

    expect(find.text('الصيدلية'), findsOneWidget);
    expect(find.text('صيدلية النور — إدلب'), findsOneWidget);
    expect(find.text('عنوان التسليم'), findsOneWidget);
    expect(find.text('شارع الثورة'), findsOneWidget);
  });

  testWidgets('ضيّقاً يسقط عمودُ السعر ويبقى الإجمالي', (tester) async {
    await _pump(tester, size: const Size(560, 1000));

    expect(find.text('سعر الوحدة'), findsNothing);
    expect(find.text('المطلوب'), findsOneWidget);
    expect(find.text('البونص'), findsOneWidget);
  });

  // جدولٌ بستّة أعمدة في لوحٍ قد يضيق — يُقاس عند عروضٍ حقيقية.
  for (final w in <double>[520, 620, 900, 1400, 1920]) {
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

      await _pump(tester, size: Size(w, 1100));

      FlutterError.onError = prev;
      expect(overflows, isEmpty, reason: overflows.take(2).join(' | '));
    });
  }
}
