// مكوّنات هيكل سطح المكتب (المرحلة ١) — وإزالة الكاميرا من ويندوز.
//
// الاختبارات تجري على الـVM المضيف، أي ويندوز هنا: فـ`kHasCameraScanner`
// كاذبة و`kIsDesktopPlatform` صادقة — وهو بالضبط السلوك المقصود فحصُه.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tawrid_app/app/theme/app_theme.dart';
import 'package:tawrid_app/core/platform/platform_caps.dart';
import 'package:tawrid_app/shared/ui/ui.dart';

Widget _app(Widget child) => ProviderScope(
      child: MaterialApp(
        theme: AppTheme.light,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(body: child),
        ),
      ),
    );

void main() {
  group('الكاميرا مرفوعة عن سطح المكتب', () {
    test('المنصّة تُسأل لا تُفترض', () {
      // ويندوز: لا ماسحَ بالكاميرا، وهي منصّةُ سطح مكتب.
      expect(kHasCameraScanner, isFalse);
      expect(kIsDesktopPlatform, isTrue);
    });

    testWidgets('زرّ المسح لا يُرسَم ولو مُرِّر له نداء', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        _app(
          AppSearchBar(
            hint: 'ابحث…',
            onScanTap: () => tapped = true,
          ),
        ),
      );

      // الأيقونة غائبة عن الشجرة أصلاً — لا مخفيّةً ولا معطَّلة.
      final scan = find.byWidgetPredicate(
        (w) => w is AppIcon && w.icon == AppIcons.scanBarcode,
      );
      expect(scan, findsNothing);
      expect(tapped, isFalse);

      // وبقيّة الشريط سليمة: أيقونة البحث في مكانها.
      expect(
        find.byWidgetPredicate(
          (w) => w is AppIcon && w.icon == AppIcons.search,
        ),
        findsOneWidget,
      );
    });
  });

  group('الاختصارات', () {
    testWidgets('Ctrl+رقم ينقل إلى القسم', (tester) async {
      final visited = <int>[];
      await tester.pumpWidget(
        _app(
          AppShortcuts(
            sectionCount: 5,
            onGoSection: visited.add,
            child: const Focus(autofocus: true, child: SizedBox.expand()),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
      await tester.pump();

      // القسم الثالث = الفهرس ٢.
      expect(visited, [2]);
    });

    testWidgets('رقمٌ بلا قسمٍ خلفه لا يُربط', (tester) async {
      final visited = <int>[];
      await tester.pumpWidget(
        _app(
          AppShortcuts(
            sectionCount: 2,
            onGoSection: visited.add,
            child: const Focus(autofocus: true, child: SizedBox.expand()),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit5);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
      await tester.pump();

      expect(visited, isEmpty);
    });

    testWidgets('F5 يبلغ الشاشة التي أعلنته', (tester) async {
      var refreshed = 0;
      await tester.pumpWidget(
        _app(
          AppShortcuts(
            sectionCount: 3,
            onGoSection: (_) {},
            child: AppScreenIntents(
              onRefresh: () => refreshed++,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.f5);
      await tester.pump();

      expect(refreshed, 1);
    });

    testWidgets('Ctrl+F ينقل التركيز إلى حقل البحث', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);

      await tester.pumpWidget(
        _app(
          AppShortcuts(
            sectionCount: 3,
            onGoSection: (_) {},
            child: AppScreenIntents(
              searchFocusNode: node,
              child: Column(
                children: [
                  TextField(focusNode: node),
                  const Expanded(child: SizedBox.expand()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(node.hasFocus, isFalse);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
      await tester.pump();

      expect(node.hasFocus, isTrue);
    });

    test('كل اختصارٍ يصف نفسه بما يعمل به', () {
      // نصُّ المفتاح مُشتقٌّ من الارتباط لا مكتوبٌ بيد.
      final byLabel = {for (final s in kAppShortcuts) s.label: s.keyLabel};
      expect(byLabel['تحديث الشاشة'], 'F5');
      expect(byLabel['تركيز البحث'], 'Ctrl+F');
      expect(byLabel['تصدير أو طباعة'], 'Ctrl+P');
      expect(byLabel['رجوع'], 'Alt+←');
      expect(sectionShortcutLabel(0), 'Ctrl+1');
    });
  });

  group('شريط الأوامر', () {
    testWidgets('المسارُ والإجراءات — والمعطَّل يبقى ظاهراً', (tester) async {
      var exported = 0;
      await tester.pumpWidget(
        _app(
          Scaffold(
            appBar: AppCommandBar(
              crumbs: [
                Crumb('الطلبات', onTap: () {}),
                const Crumb('طلب رقم ١٢٤٨'),
              ],
              actions: [
                AppToolbarButton(
                  label: 'تصدير',
                  icon: AppIcons.fileText,
                  onPressed: () => exported++,
                ),
                const AppToolbarButton(
                  label: 'إلغاء الطلبية',
                  danger: true,
                  onPressed: null,
                ),
              ],
            ),
            body: const SizedBox.expand(),
          ),
        ),
      );

      // اسمُ الشاشة وحده ظاهر؛ والمحطّةُ السابقة صارت زرَّ رجوعٍ
      // يُسمّيها في تلميحه — لا قائمةً من بندٍ واحد.
      expect(find.text('طلب رقم ١٢٤٨'), findsOneWidget);
      expect(find.text('الطلبات'), findsNothing);
      expect(
        find.byWidgetPredicate((w) =>
            w is Tooltip && (w.message ?? '').contains('رجوع إلى الطلبات')),
        findsOneWidget,
      );

      // البند المعطَّل حاضرٌ لا مخفيّ — فلا يفقد مكانَه.
      expect(find.text('إلغاء الطلبية'), findsOneWidget);

      await tester.tap(find.text('تصدير'));
      await tester.pump();
      expect(exported, 1);

      // الضغط على المعطَّل لا يفعل شيئاً ولا يرمي.
      await tester.tap(find.text('إلغاء الطلبية'));
      await tester.pump();
      expect(exported, 1);
    });
  });

  group('شريط الحالة', () {
    testWidgets('يعرض ما تنشره الشاشة ثم ينظّفه', (tester) async {
      late WidgetRef ref;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light,
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Consumer(
                builder: (context, r, _) {
                  ref = r;
                  return const Scaffold(body: AppStatusBar());
                },
              ),
            ),
          ),
        ),
      );

      expect(find.text('متّصل'), findsOneWidget);
      expect(find.textContaining('توريد'), findsOneWidget);

      ref.read(appStatusProvider.notifier).setCount('١٢٨ صنفاً');
      await tester.pump();
      expect(find.text('١٢٨ صنفاً'), findsOneWidget);

      ref.read(appStatusProvider.notifier).busy('يستورد', progress: 0.42);
      await tester.pump();
      expect(find.textContaining('يستورد'), findsOneWidget);
      expect(find.textContaining('٤٢'), findsNothing); // النسبة بأرقام لاتينية
      expect(find.textContaining('42٪'), findsOneWidget);

      ref.read(appStatusProvider.notifier).clear();
      await tester.pump();
      expect(find.text('١٢٨ صنفاً'), findsNothing);
    });
  });

  group('التوست', () {
    testWidgets('يظهر فوق المحتوى ويُغلق بزرّه', (tester) async {
      await tester.pumpWidget(
        _app(
          AppToastHost(
            child: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => AppToast.success(context, 'حُفظ العرض'),
                  child: const Text('احفظ'),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('حُفظ العرض'), findsNothing);

      await tester.tap(find.text('احفظ'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('حُفظ العرض'), findsOneWidget);

      // زرّ الإغلاق: أيقونة X داخل التوست.
      await tester.tap(
        find.byWidgetPredicate((w) => w is AppIcon && w.icon == AppIcons.x),
      );
      await tester.pump();
      expect(find.text('حُفظ العرض'), findsNothing);
    });

    testWidgets('يزول وحده بعد مدّته', (tester) async {
      await tester.pumpWidget(
        _app(
          AppToastHost(
            child: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => AppToast.show(
                    context,
                    'رسالة عابرة',
                    duration: const Duration(milliseconds: 500),
                  ),
                  child: const Text('أظهر'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('أظهر'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('رسالة عابرة'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('رسالة عابرة'), findsNothing);
    });
  });
}
