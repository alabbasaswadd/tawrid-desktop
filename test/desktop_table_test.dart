// جدولُ البيانات والتقسيم (المرحلة ٣).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tawrid_app/app/theme/app_theme.dart';
import 'package:tawrid_app/shared/ui/ui.dart';

class _Item {
  const _Item(this.id, this.name, this.price);
  final String id;
  final String name;
  final double? price;
}

const _rows = [
  _Item('a', 'أموكسيسيلين', 12500),
  _Item('b', 'باراسيتامول', 3200),
  _Item('c', 'أوميبرازول', null),
  _Item('d', 'ميتفورمين', 8100),
];

List<AppTableColumn<_Item>> _columns() => [
      AppTableColumn<_Item>(
        header: 'الصنف',
        flex: 3,
        sortBy: (r) => r.name,
        cell: (_, r) => Text(r.name),
      ),
      AppTableColumn<_Item>(
        header: 'السعر',
        flex: 1,
        numeric: true,
        sortBy: (r) => r.price,
        cell: (_, r) => Text(r.price == null ? '—' : '${r.price!.toInt()}'),
      ),
    ];

/// يضبط مقاسَ النافذة الحقيقي للاختبار.
///
/// `SizedBox` بعرض ١٤٠٠ داخل سطحِ اختبارٍ عرضه ٨٠٠ لا يُنتج نافذةً
/// عريضة بل محتوىً فائضاً — والمقاسُ هو بالضبط ما تفحصه نقاطُ الكسر.
Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(1200, 700),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: child),
    ),
  ));
  await tester.pumpAndSettle();
}

/// ترتيبُ الصفوف كما تُرسَم فعلاً، من أعلى إلى أسفل.
List<String> _rendered(WidgetTester tester) {
  final texts = <String>[];
  for (final name in const [
    'أموكسيسيلين',
    'باراسيتامول',
    'أوميبرازول',
    'ميتفورمين',
  ]) {
    final f = find.text(name);
    if (f.evaluate().isNotEmpty) texts.add(name);
  }
  texts.sort((a, b) =>
      tester.getTopLeft(find.text(a)).dy.compareTo(
            tester.getTopLeft(find.text(b)).dy,
          ));
  return texts;
}

void main() {
  group('AppDataTable', () {
    testWidgets('يرسم ترويسةً وصفوفاً', (tester) async {
      await _pump(tester, AppDataTable<_Item>(
        rows: _rows,
        columns: _columns(),
        rowId: (r) => r.id,
      ));

      expect(find.text('الصنف'), findsOneWidget);
      expect(find.text('السعر'), findsOneWidget);
      expect(find.text('أموكسيسيلين'), findsOneWidget);
      expect(find.text('—'), findsOneWidget, reason: 'سعرٌ غائب يُرسَم شرطة');
    });

    testWidgets('النقر على الترويسة يفرز ثم يعكس', (tester) async {
      await _pump(tester, AppDataTable<_Item>(
        rows: _rows,
        columns: _columns(),
        rowId: (r) => r.id,
      ));

      await tester.tap(find.text('الصنف'));
      await tester.pumpAndSettle();
      final asc = _rendered(tester);
      expect(asc.first, 'أموكسيسيلين');

      await tester.tap(find.text('الصنف'));
      await tester.pumpAndSettle();
      final desc = _rendered(tester);
      expect(desc, asc.reversed.toList());
    });

    testWidgets('الفارغُ آخراً في الاتجاهين', (tester) async {
      await _pump(tester, AppDataTable<_Item>(
        rows: _rows,
        columns: _columns(),
        rowId: (r) => r.id,
      ));

      await tester.tap(find.text('السعر'));
      await tester.pumpAndSettle();
      expect(_rendered(tester).last, 'أوميبرازول');

      await tester.tap(find.text('السعر'));
      await tester.pumpAndSettle();
      expect(_rendered(tester).last, 'أوميبرازول',
          reason: 'غيابُ القيمة ليس أصغرَ قيمة');
    });

    testWidgets('نقرتان تفتحان الصفّ', (tester) async {
      _Item? opened;
      await _pump(tester, AppDataTable<_Item>(
        rows: _rows,
        columns: _columns(),
        rowId: (r) => r.id,
        onActivate: (r) => opened = r,
      ));

      await tester.tap(find.text('باراسيتامول'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('باراسيتامول'));
      await tester.pumpAndSettle();

      expect(opened?.id, 'b');
    });

    testWidgets('الأسهم تتنقّل و Enter يفتح', (tester) async {
      _Item? opened;
      await _pump(tester, AppDataTable<_Item>(
        rows: _rows,
        columns: _columns(),
        rowId: (r) => r.id,
        onActivate: (r) => opened = r,
      ));

      // نقرةٌ تُعطي التركيز وتضع المؤشّر على الصفّ الأول.
      await tester.tap(find.text('أموكسيسيلين'));
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(opened?.id, 'b', reason: 'سهمٌ واحد من الأول إلى الثاني');
    });

    testWidgets('Ctrl+A يحدّد الكل و Esc يُلغي', (tester) async {
      await _pump(tester, AppDataTable<_Item>(
        rows: _rows,
        columns: _columns(),
        rowId: (r) => r.id,
        bulkActionsBuilder: (sel, clear) =>
            AppTableBulkBar(count: sel.length, onClear: clear),
      ));

      await tester.tap(find.text('أموكسيسيلين'));
      await tester.pumpAndSettle();
      expect(find.text('حُدِّد 1'), findsOneWidget);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
      await tester.pumpAndSettle();
      expect(find.text('حُدِّد 4'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.textContaining('حُدِّد'), findsNothing);
    });

    testWidgets('Ctrl+نقر يضيف، و Shift+نقر يأخذ مدى', (tester) async {
      await _pump(tester, AppDataTable<_Item>(
        rows: _rows,
        columns: _columns(),
        rowId: (r) => r.id,
        bulkActionsBuilder: (sel, clear) =>
            AppTableBulkBar(count: sel.length, onClear: clear),
      ));

      await tester.tap(find.text('أموكسيسيلين'));
      await tester.pumpAndSettle();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
      await tester.tap(find.text('أوميبرازول'));
      await tester.pumpAndSettle();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
      expect(find.text('حُدِّد 2'), findsOneWidget);

      // Shift من المرساة (أوميبرازول، الفهرس ٢) إلى الأخير (٣).
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
      await tester.tap(find.text('ميتفورمين'));
      await tester.pumpAndSettle();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
      expect(find.text('حُدِّد 2'), findsOneWidget);
    });

    testWidgets('تحت عرض الكسر يعود بطاقاتٍ', (tester) async {
      await _pump(
        tester,
        AppDataTable<_Item>(
          rows: _rows,
          columns: _columns(),
          rowId: (r) => r.id,
          minTableWidth: 760,
          cardBuilder: (_, r) => AppCard(child: Text('بطاقة ${r.name}')),
        ),
        size: const Size(500, 700),
      );

      expect(find.text('بطاقة أموكسيسيلين'), findsOneWidget);
      // لا ترويسةَ جدولٍ في وضع البطاقات.
      expect(find.text('الصنف'), findsNothing);
    });

    testWidgets('ألفا صفٍّ تُبنى منها المرئيّةُ وحدها', (tester) async {
      final many = List.generate(
        2000,
        (i) => _Item('id$i', 'صنف $i', i.toDouble()),
      );
      await _pump(tester, AppDataTable<_Item>(
        rows: many,
        columns: _columns(),
        rowId: (r) => r.id,
      ));

      // التمرير الافتراضي: الصفوف البعيدة ليست في الشجرة.
      expect(find.text('صنف 0'), findsOneWidget);
      expect(find.text('صنف 1999'), findsNothing);

      final built = tester.widgetList(find.byType(AppCard)).length;
      expect(built, 0, reason: 'جدولٌ لا بطاقات');
    });
  });

  group('AppSplitView', () {
    testWidgets('عريضاً: القائمةُ واللوحُ معاً', (tester) async {
      await _pump(
        tester,
        const AppSplitView(
          master: Text('القائمة'),
          detail: Text('التفاصيل'),
        ),
        size: const Size(1400, 700),
      );

      expect(find.text('القائمة'), findsOneWidget);
      expect(find.text('التفاصيل'), findsOneWidget);
    });

    testWidgets('بلا تحديدٍ يظهر النائب', (tester) async {
      await _pump(
        tester,
        const AppSplitView(master: Text('القائمة'), detail: null),
        size: const Size(1400, 700),
      );

      expect(find.text('اختر صفّاً لعرض تفاصيله'), findsOneWidget);
    });

    testWidgets('ضيّقاً: القائمةُ وحدها', (tester) async {
      await _pump(
        tester,
        const AppSplitView(
          master: Text('القائمة'),
          detail: Text('التفاصيل'),
          breakpoint: 1300,
        ),
        size: const Size(900, 700),
      );

      expect(find.text('القائمة'), findsOneWidget);
      expect(find.text('التفاصيل'), findsNothing);
    });
  });
}
