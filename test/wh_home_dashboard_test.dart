// الرئيسية بعد ترحيلها (المرحلة ٤): لوحةُ معلومات — مؤشّراتٌ ثم
// عمودان، لا عمودٌ واحد يُمرَّر.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tawrid_app/app/theme/app_theme.dart';
import 'package:tawrid_app/features/wh_home/wh_home_page.dart';
import 'package:tawrid_app/models/enums.dart';
import 'package:tawrid_app/models/sales_offer_models.dart';
import 'package:tawrid_app/models/supply_order_models.dart';
import 'package:tawrid_app/repositories/notification_repository.dart';
import 'package:tawrid_app/repositories/sales_offer_repository.dart';
import 'package:tawrid_app/repositories/supply_order_repository.dart';
import 'package:tawrid_app/shared/ui/ui.dart';

SupplyOrderSummary _order(String id, String number, SupplyOrderStatus st) =>
    SupplyOrderSummary(
      id: id,
      orderNumber: number,
      status: st,
      warehouseName: 'مستودعي',
      warehouseCity: 'دمشق',
      itemCount: 4,
      createdOn: DateTime(2026, 12, 20),
      invoiceCreated: false,
      totalAmount: 250000,
      pharmacyName: 'صيدلية $number',
      pharmacyCity: 'المزّة',
    );

final _orders = [
  _order('o1', 'TW-1001', SupplyOrderStatus.pending),
  _order('o2', 'TW-1002', SupplyOrderStatus.pending),
  _order('o3', 'TW-1003', SupplyOrderStatus.processing),
];

/// طلبيةٌ عمرُها [daysAgo] يوماً — المخطّطاتُ تُقاس على اليوم، فلا
/// يصلح لها تاريخٌ مثبَّت يشيخ مع الأيام.
SupplyOrderSummary _aged(
  String id,
  int daysAgo, {
  SupplyOrderStatus st = SupplyOrderStatus.pending,
  double amount = 100000,
}) =>
    SupplyOrderSummary(
      id: id,
      orderNumber: 'TW-$id',
      status: st,
      warehouseName: 'مستودعي',
      warehouseCity: 'دمشق',
      itemCount: 2,
      createdOn: DateTime.now().subtract(Duration(days: daysAgo)),
      invoiceCreated: false,
      totalAmount: amount,
      pharmacyName: 'صيدلية',
      pharmacyCity: 'المزّة',
    );

class _FakeOrders implements SupplyOrderRepository {
  _FakeOrders([this.rows]);

  final List<SupplyOrderSummary>? rows;
  int calls = 0;
  int? lastLimit;

  @override
  Future<List<SupplyOrderSummary>> getWarehouseOrders({
    SupplyOrderStatus? status,
    int limit = 20,
    int offset = 0,
  }) async {
    calls++;
    lastLimit = limit;
    return rows ?? _orders;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

class _FakeOffers implements SalesOfferRepository {
  @override
  Future<List<SalesOfferSummary>> getMyOffers({
    SalesOfferStatus? status,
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
  _FakeOrders? orders,
  Size size = const Size(1500, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      supplyOrderRepositoryProvider.overrideWithValue(orders ?? _FakeOrders()),
      salesOfferRepositoryProvider.overrideWithValue(_FakeOffers()),
      whUnreadCountProvider.overrideWith((ref) => Completer<int>().future),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: AppShortcuts(
          sectionCount: 5,
          onGoSection: (_) {},
          child: const WhHomePage(),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('شريطُ أوامرٍ بدل شريط الترحيب', (tester) async {
    await _pump(tester);

    expect(find.byType(AppCommandBar), findsOneWidget);
    expect(find.text('الرئيسية'), findsOneWidget);
    // اسمُ المستودع وتحيّتُه يحملهما الشريطُ الجانبي، فلا يُكرَّران هنا.
    expect(find.byType(WelcomeTopBar), findsNothing);
    expect(find.text('الإشعارات'), findsOneWidget);
  });

  testWidgets('المؤشّراتُ والقسمان حاضرة', (tester) async {
    await _pump(tester);

    expect(find.text('طلبات جديدة'), findsOneWidget);
    expect(find.text('الطلبات الجديدة'), findsOneWidget);
    expect(find.text('ماذا تريد أن تفعل؟'), findsOneWidget);
  });

  testWidgets('عريضاً: القسمان جنباً إلى جنب', (tester) async {
    await _pump(tester);

    final ordersX = tester.getTopLeft(find.text('الطلبات الجديدة')).dx;
    final actionsX = tester.getTopLeft(find.text('ماذا تريد أن تفعل؟')).dx;

    // المؤشّراتُ في بداية القراءة (يميناً) والطلباتُ في نهايتها
    // (يساراً) — أي أن إحداثيّ الطلبات أصغر.
    expect(ordersX, lessThan(actionsX),
        reason: 'الطلباتُ يساراً والمؤشّراتُ يميناً');
  });

  testWidgets('ضيّقاً: عمودٌ واحد، والطلباتُ أولاً', (tester) async {
    await _pump(tester, size: const Size(820, 900));

    final ordersY = tester.getTopLeft(find.text('الطلبات الجديدة')).dy;
    final actionsY = tester.getTopLeft(find.text('ماذا تريد أن تفعل؟')).dy;

    // تحت بعضهما لا بجانبهما — والطلباتُ فوق: هي ما ينتظر قراراً،
    // ودفنُها تحت الإجراءات يُخفي ما جاء المستخدم من أجله.
    expect(ordersY, lessThan(actionsY));
  });

  testWidgets('F5 يُعيد الجلب', (tester) async {
    final repo = _FakeOrders();
    await _pump(tester, orders: repo);
    expect(repo.calls, 1);

    await tester.sendKeyEvent(LogicalKeyboardKey.f5);
    await tester.pumpAndSettle();

    expect(repo.calls, 2);
  });

  // ── الأزرارُ المكرّرة ─────────────────────────────────────────────
  testWidgets('ما تحمله شجرةُ التنقّل لا يُكرَّر زرّاً', (tester) async {
    await _pump(tester);

    // هذه الثلاثةُ مداخلُها في الشريط الجانبي الدائم.
    expect(find.text('أدويتي'), findsNothing);
    expect(find.text('الطلبيات الواردة'), findsNothing);
    expect(find.text('عروضي'), findsNothing);

    // وهذان إجراءان يبدآن عملاً، لا وجهتان — فيبقيان.
    expect(find.text('إنشاء عرض جديد'), findsOneWidget);
    expect(find.text('استيراد مخزون من ملف'), findsOneWidget);
  });

  // ── المخطّطات ────────────────────────────────────────────────────
  testWidgets('المخطّطان حاضران مكان الأزرار', (tester) async {
    await _pump(tester);

    expect(find.text('حركة الطلبات'), findsOneWidget);
    expect(find.byType(AppBarChart), findsOneWidget);
    expect(find.text('أين يقف العمل'), findsOneWidget);
    expect(find.byType(AppPipelineBar), findsOneWidget);
  });

  testWidgets('المخطّطُ أربعةَ عشرَ عموداً حين تكفي البيانات',
      (tester) async {
    await _pump(tester, orders: _FakeOrders([_aged('a', 1), _aged('b', 9)]));

    final chart = tester.widget<AppBarChart>(find.byType(AppBarChart));
    expect(chart.bars.length, 14);
    expect(find.text('آخر 14 يوماً'), findsOneWidget);
  });

  testWidgets('المخطّطُ يُقصَّر ويقول إنه قُصِّر حين تُقطَع الصفحة',
      (tester) async {
    // صفحةٌ ممتلئة (٢٠٠) كلُّها من آخر ثلاثة أيام: ثمّةَ أقدمُ لم يصلنا،
    // فرسمُ أربعةَ عشرَ عموداً يقول «أيّامٌ خاوية» وهي ليست خاوية —
    // بل خارج ما جُلب.
    final rows = [for (var i = 0; i < 200; i++) _aged('x$i', i % 3)];
    await _pump(tester, orders: _FakeOrders(rows));

    final chart = tester.widget<AppBarChart>(find.byType(AppBarChart));
    expect(chart.bars.length, lessThan(14));
    expect(find.textContaining('خارج ما جُلب'), findsOneWidget);
  });

  testWidgets('يُجلَب مدىً يكفي المخطّط', (tester) async {
    final repo = _FakeOrders();
    await _pump(tester, orders: repo);

    // خمسون لا تغطّي أسبوعين لمستودعٍ نشط.
    expect(repo.lastLimit, 200);
  });

  // ── الاتّجاه ──────────────────────────────────────────────────────
  testWidgets('اتّجاهُ الأسبوع يُقاس على الأسبوع قبله', (tester) async {
    // ستٌّ هذا الأسبوع، وثلاثٌ في الذي قبله → صعودٌ مئة بالمئة.
    final rows = [
      for (var i = 0; i < 6; i++) _aged('n$i', i % 7),
      for (var i = 0; i < 3; i++) _aged('p$i', 7 + (i % 7)),
    ];
    await _pump(tester, orders: _FakeOrders(rows));

    expect(find.text('طلبية هذا الأسبوع'), findsOneWidget);
    expect(find.textContaining('100٪'), findsOneWidget);
    expect(find.textContaining('▲'), findsOneWidget);
  });

  testWidgets('بلا أسبوعٍ سابق لا تُخترَع نسبة', (tester) async {
    // القسمةُ على صفرٍ تعطي ما لا نهاية، و«زيادةٌ بما لا نهاية» ليست خبراً.
    await _pump(tester, orders: _FakeOrders([_aged('a', 1), _aged('b', 2)]));

    expect(find.textContaining('٪'), findsNothing);
  });

  testWidgets('مبيعاتُ الأسبوع لا تحسب الملغاة', (tester) async {
    final rows = [
      _aged('a', 1, amount: 100000),
      _aged('b', 2, amount: 50000, st: SupplyOrderStatus.cancelled),
    ];
    await _pump(tester, orders: _FakeOrders(rows));

    expect(find.text('مبيعات الأسبوع'), findsOneWidget);
    expect(find.textContaining('150'), findsNothing,
        reason: 'الملغاةُ ليست مبيعاً');
  });

  testWidgets('لا «سلّة» في لوحة المستودع', (tester) async {
    // السلّةُ لغةُ صيدلية. والمستودعُ عنده طلبياتٌ واردة يُجهّزها،
    // وموضعُها شريطُ «أين يقف العمل».
    final rows = [
      _aged('a', 1, st: SupplyOrderStatus.processing),
      _aged('b', 2, st: SupplyOrderStatus.confirmed),
    ];
    await _pump(tester, orders: _FakeOrders(rows));

    expect(find.textContaining('سلتك'), findsNothing);
    expect(find.textContaining('سلّتك'), findsNothing);

    // وما كان يقوله البانرُ يقوله الشريطُ مفصّلاً.
    expect(find.text('قيد التجهيز 1'), findsOneWidget);
    expect(find.text('مؤكَّدة 1'), findsOneWidget);
  });

  testWidgets('العدّاداتُ تُوزَّع على سطورها بالتساوي', (tester) async {
    // أربعةُ عدّاداتٍ على شريطٍ يسع ثلاثةً تُرى ثلاثةً ثم واحداً
    // يتيماً وإلى جانبه فراغٌ بعرض اثنين. والصحيحُ اثنان ثم اثنان.
    await _pump(tester, size: const Size(760, 1200));

    final tiles = find.byType(SummaryCounter);
    expect(tiles, findsNWidgets(4));

    final tops = [
      for (var i = 0; i < 4; i++)
        tester.getTopLeft(tiles.at(i)).dy.roundToDouble(),
    ];
    final rows = tops.toSet().toList()..sort();
    expect(rows.length, 2, reason: 'سطران');

    final inFirst = tops.where((t) => t == rows.first).length;
    expect(inFirst, 2, reason: 'اثنان ثم اثنان — لا ثلاثةٌ ويتيم');
  });

  // ── الفيض ────────────────────────────────────────────────────────
  // المخطّطُ يسكن العمودَ الجانبي وهو أضيقُ نصفِ المحتوى، وفيه أربعةَ
  // عشرَ عموداً وسطرُ عناوينها. فيُقاس عند عروضٍ حقيقية.
  for (final w in <double>[820, 1100, 1400, 1920]) {
    testWidgets('لا فيضَ في الرئيسية عند ${w.toInt()} بكسل', (tester) async {
      final overflows = <String>[];
      final prev = FlutterError.onError;
      FlutterError.onError = (d) {
        if (d.exceptionAsString().contains('overflowed')) {
          overflows.add(d.exceptionAsString());
        } else {
          prev?.call(d);
        }
      };

      final rows = [for (var i = 0; i < 40; i++) _aged('f$i', i % 14)];
      await _pump(tester, orders: _FakeOrders(rows), size: Size(w, 1000));

      FlutterError.onError = prev;
      expect(overflows, isEmpty, reason: overflows.take(2).join(' | '));
    });
  }
}
