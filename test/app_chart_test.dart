// مخطّطا اللوحة.
//
// ما يُختبَر ليس شكلَها بل صدقُها: عمودٌ بصفرٍ يبقى مرئياً، والقيمةُ
// العظمى تملأ الارتفاع، وقسمةٌ على صفرٍ لا ترمي.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tawrid_app/app/theme/app_theme.dart';
import 'package:tawrid_app/shared/ui/ui.dart';

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(600, 400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: child)),
    ),
  ));
  await tester.pumpAndSettle();
}

/// ارتفاعُ العمود رقمَ [i] كما رُسم.
double _barHeight(WidgetTester tester, int i) {
  final boxes = find.descendant(
    of: find.byType(AppBarChart),
    matching: find.byType(Align),
  );
  final align = boxes.at(i);
  return tester.getSize(find.descendant(of: align, matching: find.byType(Container)).first).height;
}

void main() {
  group('AppBarChart', () {
    testWidgets('الأعظمُ يملأ الارتفاع، والأصغرُ أقصرُ منه', (tester) async {
      await _pump(tester, const AppBarChart(
        height: 100,
        bars: [
          ChartBar(value: 2, label: '١'),
          ChartBar(value: 10, label: '٢'),
          ChartBar(value: 5, label: '٣'),
        ],
      ));

      final a = _barHeight(tester, 0);
      final b = _barHeight(tester, 1);
      final c = _barHeight(tester, 2);

      expect(b, greaterThan(c));
      expect(c, greaterThan(a));
      expect(b, closeTo(96, 1), reason: 'الأعظمُ يبلغ أعلى المنطقة');
    });

    testWidgets('يومٌ بصفرٍ يبقى له أثرٌ يُرى', (tester) async {
      await _pump(tester, const AppBarChart(
        height: 100,
        bars: [
          ChartBar(value: 0, label: '١'),
          ChartBar(value: 8, label: '٢'),
        ],
      ));

      // لا يختفي: الصفرُ خبرٌ أيضاً.
      expect(_barHeight(tester, 0), greaterThan(0));
      expect(_barHeight(tester, 0), lessThan(5));
    });

    testWidgets('كلُّ القيم أصفار — لا قسمةَ على صفر', (tester) async {
      await _pump(tester, const AppBarChart(
        height: 100,
        bars: [
          ChartBar(value: 0, label: '١'),
          ChartBar(value: 0, label: '٢'),
        ],
      ));

      expect(tester.takeException(), isNull);
      expect(find.byType(AppBarChart), findsOneWidget);
    });

    testWidgets('بلا أعمدةٍ يقول ذلك', (tester) async {
      await _pump(tester, const AppBarChart(
        bars: [],
        emptyMessage: 'لا حركة',
      ));

      expect(find.text('لا حركة'), findsOneWidget);
    });

    testWidgets('التلميحُ يحمل الرقم', (tester) async {
      await _pump(tester, const AppBarChart(
        bars: [ChartBar(value: 3, label: '١', tooltip: '1/1 — 3 طلبية')],
      ));

      expect(
        find.byWidgetPredicate(
            (w) => w is Tooltip && w.message == '1/1 — 3 طلبية'),
        findsOneWidget,
      );
    });
  });

  group('AppPipelineBar', () {
    testWidgets('الشرائحُ بنسبة أعدادها', (tester) async {
      await _pump(tester, AppPipelineBar(
        segments: [
          PipelineSegment(label: 'أ', count: 3, color: Colors.red),
          PipelineSegment(label: 'ب', count: 1, color: Colors.blue),
        ],
      ));

      final flexes = tester
          .widgetList<Expanded>(find.descendant(
            of: find.byType(AppPipelineBar),
            matching: find.byType(Expanded),
          ))
          .map((e) => e.flex)
          .toList();

      expect(flexes, [3, 1]);
    });

    testWidgets('الشريحةُ تُرسَم بارتفاعٍ ملموس', (tester) async {
      // لا يكفي أن تكون في الشجرة: كانت تُرسَم بارتفاعٍ صفر، فيظهر
      // المفتاحُ وحده ولا شريطَ فوقه — ولم يكن في ذلك خطأٌ ولا تحذير.
      await _pump(tester, AppPipelineBar(
        height: 10,
        segments: [
          PipelineSegment(label: 'أ', count: 3, color: Colors.red),
          PipelineSegment(label: 'ب', count: 1, color: Colors.blue),
        ],
      ));

      final boxes = find.descendant(
        of: find.byType(AppPipelineBar),
        matching: find.byType(ColoredBox),
      );
      expect(boxes, findsNWidgets(2));

      for (var i = 0; i < 2; i++) {
        expect(tester.getSize(boxes.at(i)).height, 10,
            reason: 'الشريحةُ تملأ ارتفاع الشريط');
        expect(tester.getSize(boxes.at(i)).width, greaterThan(0));
      }
    });

    testWidgets('الشريحةُ الصفرية تسقط من الشريط والمفتاح', (tester) async {
      await _pump(tester, AppPipelineBar(
        segments: [
          PipelineSegment(label: 'حاضرة', count: 2, color: Colors.red),
          PipelineSegment(label: 'غائبة', count: 0, color: Colors.blue),
        ],
      ));

      expect(find.text('حاضرة 2'), findsOneWidget);
      expect(find.textContaining('غائبة'), findsNothing);
    });

    testWidgets('بلا شيءٍ مفتوح يقول ذلك', (tester) async {
      await _pump(tester, AppPipelineBar(
        segments: [
          PipelineSegment(label: 'أ', count: 0, color: Colors.red),
        ],
        emptyMessage: 'لا طلباتٍ مفتوحة',
      ));

      expect(find.text('لا طلباتٍ مفتوحة'), findsOneWidget);
    });
  });

  group('SummaryCounter — الاتّجاه', () {
    testWidgets('الصعودُ سهمٌ ونسبة', (tester) async {
      await _pump(tester, const SummaryCounter(
        value: '12',
        label: 'طلبية',
        icon: AppIcons.clock,
        delta: 25,
      ));

      expect(find.textContaining('٢٥٪'), findsNothing);
      expect(find.textContaining('25٪'), findsOneWidget);
      expect(find.textContaining('▲'), findsOneWidget);
    });

    testWidgets('الهبوطُ سهمٌ معكوس', (tester) async {
      await _pump(tester, const SummaryCounter(
        value: '3',
        label: 'طلبية',
        icon: AppIcons.clock,
        delta: -40,
      ));

      expect(find.textContaining('▼'), findsOneWidget);
      expect(find.textContaining('40٪'), findsOneWidget);
    });

    testWidgets('الثباتُ بلا سهم', (tester) async {
      await _pump(tester, const SummaryCounter(
        value: '7',
        label: 'طلبية',
        icon: AppIcons.clock,
        delta: 0,
      ));

      expect(find.textContaining('▲'), findsNothing);
      expect(find.textContaining('▼'), findsNothing);
      expect(find.textContaining('ثابت'), findsOneWidget);
    });

    testWidgets('بلا اتّجاهٍ لا يُرسم شيء', (tester) async {
      await _pump(tester, const SummaryCounter(
        value: '7',
        label: 'طلبية',
        icon: AppIcons.clock,
      ));

      expect(find.textContaining('ثابت'), findsNothing);
      expect(find.textContaining('٪'), findsNothing);
    });
  });
}
