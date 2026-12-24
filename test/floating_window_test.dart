// النافذةُ العائمة — تُسحَب وتُغلَق ولا تحجب ما تحتها.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tawrid_app/app/theme/app_theme.dart';
import 'package:tawrid_app/shared/ui/ui.dart';

Future<void> _pump(WidgetTester tester, void Function(BuildContext) onOpen,
    {VoidCallback? onBehind}) async {
  tester.view.physicalSize = const Size(1400, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: Builder(
          builder: (context) => Stack(
            children: [
              // سطحٌ خلف النافذة — يُستعمل لإثبات أنها غيرُ حاجزة.
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onBehind,
                  child: const SizedBox.expand(),
                ),
              ),
              Center(
                child: ElevatedButton(
                  onPressed: () => onOpen(context),
                  child: const Text('افتح'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() {
    for (final id in ['c1', 'c2']) {
      AppFloatingWindow.close(id);
    }
  });

  testWidgets('تُفتح بترويستها ومحتواها', (tester) async {
    await _pump(tester, (context) {
      AppFloatingWindow.open(
        context,
        id: 'c1',
        title: 'صيدلية النور',
        subtitle: 'بشأن الطلب TW-1001',
        builder: (_) => const Center(child: Text('نصُّ المحادثة')),
      );
    });

    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();

    expect(find.text('صيدلية النور'), findsOneWidget);
    expect(find.text('بشأن الطلب TW-1001'), findsOneWidget);
    expect(find.text('نصُّ المحادثة'), findsOneWidget);
    expect(AppFloatingWindow.isOpen('c1'), isTrue);
  });

  testWidgets('تُغلق بزرّها', (tester) async {
    await _pump(tester, (context) {
      AppFloatingWindow.open(
        context,
        id: 'c1',
        title: 'صيدلية النور',
        builder: (_) => const Text('محتوى'),
      );
    });
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('إغلاق'));
    await tester.pumpAndSettle();

    expect(find.text('صيدلية النور'), findsNothing);
    expect(AppFloatingWindow.isOpen('c1'), isFalse);
  });

  testWidgets('تُنقَل بسحب ترويستها', (tester) async {
    await _pump(tester, (context) {
      AppFloatingWindow.open(
        context,
        id: 'c1',
        title: 'صيدلية النور',
        builder: (_) => const Text('محتوى'),
      );
    });
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();

    final before = tester.getTopLeft(find.text('صيدلية النور'));

    await tester.drag(find.text('صيدلية النور'), const Offset(120, -160));
    await tester.pumpAndSettle();

    final after = tester.getTopLeft(find.text('صيدلية النور'));
    expect(after.dx, greaterThan(before.dx), reason: 'انتقلت أفقياً');
    expect(after.dy, lessThan(before.dy), reason: 'وارتفعت');
  });

  testWidgets('لا تخرج عن حدود النافذة مهما سُحبت', (tester) async {
    await _pump(tester, (context) {
      AppFloatingWindow.open(
        context,
        id: 'c1',
        title: 'صيدلية النور',
        builder: (_) => const Text('محتوى'),
      );
    });
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();

    // سحبٌ عنيف إلى خارج الشاشة.
    await tester.drag(find.text('صيدلية النور'), const Offset(5000, -5000));
    await tester.pumpAndSettle();

    final box = tester.getRect(find.byType(Material).last);
    expect(box.top, greaterThanOrEqualTo(-0.5));
    expect(box.left, greaterThanOrEqualTo(-0.5));
    // وما زالت مقروءة.
    expect(find.text('صيدلية النور'), findsOneWidget);
  });

  testWidgets('نداءٌ ثانٍ بنفس المعرّف لا يُكرّرها', (tester) async {
    await _pump(tester, (context) {
      AppFloatingWindow.open(
        context,
        id: 'c1',
        title: 'صيدلية النور',
        builder: (_) => const Text('محتوى'),
      );
    });

    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();

    expect(find.text('صيدلية النور'), findsOneWidget,
        reason: 'نسخةٌ واحدة لا نسختان');
  });

  testWidgets('غيرُ حاجزة — ما تحتها يبقى قابلاً للنقر', (tester) async {
    var behind = 0;
    await _pump(
      tester,
      (context) {
        AppFloatingWindow.open(
          context,
          id: 'c1',
          title: 'صيدلية النور',
          builder: (_) => const Text('محتوى'),
        );
      },
      onBehind: () => behind++,
    );

    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();
    final opened = behind;

    // نقرةٌ في ناحيةٍ بعيدةٍ عن الصندوق العائم.
    await tester.tapAt(const Offset(1200, 120));
    await tester.pumpAndSettle();

    expect(behind, greaterThan(opened),
        reason: 'الحاجزُ المعتم كان سيبتلع هذه النقرة');
  });
}
