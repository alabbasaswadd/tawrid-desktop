// أسطح سطح المكتب (المرحلة ٢): الحوار، والقائمة، واللوح الجانبي.
//
// تجري على ويندوز، أي `kIsDesktopPlatform` صادقة — فالفرعُ المفحوص هو
// الفرعُ المكتبي: حوارٌ لا ورقةٌ صاعدة.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tawrid_app/app/theme/app_theme.dart';
import 'package:tawrid_app/shared/ui/ui.dart';

Widget _host(void Function(BuildContext) onReady) => MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => onReady(context),
                child: const Text('افتح'),
              ),
            ),
          ),
        ),
      ),
    );

/// يُغلق ما بقي مفتوحاً من حوارٍ أو لوح.
///
/// اختبارٌ يترك مساره مفتوحاً يُلوّث ما بعده في الملف نفسه: فتنهار
/// اختباراتٌ سليمة بأخطاء تخطيطٍ لا علاقة لها بما تفحصه.
Future<void> _closeAny(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await tester.pumpAndSettle();
}

/// يفكّ الشجرة في نهاية كل اختبار.
///
/// اختبارات الحوارات تتشارك ربطاً واحداً، وحوارٌ أو تلميحٌ يبقى في
/// الطبقة العلوية يُسقِط الاختبار التالي بخطأ تخطيطٍ لا علاقة له بما
/// يفحصه — وهو ما ظهر هنا فعلاً: كل اختبارٍ ينجح منفرداً ويسقط بالترتيب.
void _unmountAfter(WidgetTester tester) {
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}

void main() {
  group('showAppModal', () {
    testWidgets('على سطح المكتب حوارٌ بترويسة لا ورقةٌ صاعدة', (tester) async {
      _unmountAfter(tester);
      await tester.pumpWidget(_host((context) {
        showAppModal<void>(
          context,
          title: 'موظّف جديد',
          builder: (_) => const SizedBox(height: 120, child: Text('المحتوى')),
        );
      }));

      await tester.tap(find.text('افتح'));
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('موظّف جديد'), findsOneWidget);
      expect(find.text('المحتوى'), findsOneWidget);

      await _closeAny(tester);
    });

    testWidgets('Esc يُغلق الحوار', (tester) async {
      _unmountAfter(tester);
      await tester.pumpWidget(_host((context) {
        showAppModal<void>(
          context,
          title: 'حوار',
          builder: (_) => const SizedBox(height: 80),
        );
      }));

      await tester.tap(find.text('افتح'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
    });

    testWidgets('السطحُ الشفّاف بلا ترويسةٍ ولا سطحٍ مزدوج', (tester) async {
      _unmountAfter(tester);
      await tester.pumpWidget(_host((context) {
        showAppModal<void>(
          context,
          title: 'لا يظهر',
          transparentSurface: true,
          builder: (_) => const SizedBox(height: 80, child: Text('يرسم نفسه')),
        );
      }));

      await tester.tap(find.text('افتح'));
      await tester.pumpAndSettle();

      expect(find.text('يرسم نفسه'), findsOneWidget);
      // المحتوى يرسم سطحَه، فلا تُفرَض عليه ترويسةٌ فوقه.
      expect(find.text('لا يظهر'), findsNothing);

      await _closeAny(tester);
    });
  });

  group('AppDialog.confirm', () {
    testWidgets('يعود بالتأكيد وبالإلغاء', (tester) async {
      _unmountAfter(tester);
      bool? answer;
      await tester.pumpWidget(_host((context) async {
        answer = await AppDialog.confirm(
          context,
          title: 'إيقاف العرض',
          message: 'لن تراه الصيدليات بعد الإيقاف.',
          confirmLabel: 'إيقاف',
          cancelLabel: 'تراجع',
          danger: true,
        );
      }));

      await tester.tap(find.text('افتح'));
      await tester.pumpAndSettle();
      expect(find.text('لن تراه الصيدليات بعد الإيقاف.'), findsOneWidget);

      await tester.tap(find.text('تراجع'));
      await tester.pumpAndSettle();
      expect(answer, isFalse);

      await tester.tap(find.text('افتح'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('إيقاف'));
      await tester.pumpAndSettle();
      expect(answer, isTrue);
    });

    testWidgets('Enter يؤكّد غيرَ الخطِر', (tester) async {
      _unmountAfter(tester);
      bool? safe;
      await tester.pumpWidget(_host((context) async {
        safe = await AppDialog.confirm(
          context,
          title: 'حفظ',
          message: 'هل تحفظ التغييرات؟',
        );
      }));

      await tester.tap(find.text('افتح'));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(safe, isTrue);
    });

    // الخطِر: `Enter` لا يصل إليه — حذفٌ بضغطةٍ عابرة ليس تأكيداً.
    testWidgets('Enter لا يؤكّد الخطِر', (tester) async {
      _unmountAfter(tester);
      bool? risky;
      await tester.pumpWidget(_host((context) async {
        risky = await AppDialog.confirm(
          context,
          title: 'حذف',
          message: 'لا يمكن التراجع.',
          danger: true,
        );
      }));

      await tester.tap(find.text('افتح'));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(risky, isNull, reason: 'الحوار ما زال مفتوحاً');
      expect(find.text('لا يمكن التراجع.'), findsOneWidget);

      // يُغلق قبل نهاية الاختبار: حوارٌ متروكٌ مفتوحاً يُلوّث ما بعده.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
    });
  });

  group('AppDialog.prompt', () {
    testWidgets('يرفض القيمة غير الصالحة ولا يُغلق', (tester) async {
      _unmountAfter(tester);
      String? value;
      var returned = false;
      await tester.pumpWidget(_host((context) async {
        value = await AppDialog.prompt(
          context,
          title: 'تعيين كلمة مرور',
          message: 'كلمة مرور جديدة.',
          note: 'الجلسة الحالية تبقى صالحة.',
          confirmLabel: 'تعيين',
          validate: (v) => v.length < 6 ? 'لا تقلّ عن ٦ أحرف' : null,
        );
        returned = true;
      }));

      await tester.tap(find.text('افتح'));
      await tester.pumpAndSettle();
      expect(find.text('كلمة مرور جديدة.'), findsOneWidget);
      expect(find.text('الجلسة الحالية تبقى صالحة.'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), '123');
      await tester.pumpAndSettle();
      await tester.tap(find.text('تعيين'));
      await tester.pumpAndSettle();

      expect(find.text('لا تقلّ عن ٦ أحرف'), findsOneWidget);
      expect(returned, isFalse, reason: 'الحوار يبقى مفتوحاً حتى يصحّ');

      await tester.enterText(find.byType(TextFormField), 'abcdef');
      await tester.pumpAndSettle();
      await tester.tap(find.text('تعيين'));
      await tester.pumpAndSettle();
      expect(value, 'abcdef');
    });
  });

  group('AppMenu', () {
    testWidgets('البندُ المعطَّل يبقى ظاهراً ولا يُنفَّذ', (tester) async {
      _unmountAfter(tester);
      var ran = 0;
      await tester.pumpWidget(_host((context) {
        showAppMenu(
          context,
          title: 'خيارات الطلب',
          position: const Offset(300, 200),
          items: [
            AppMenuItem(
              label: 'مراسلة الصيدلية',
              shortcut: 'Ctrl+M',
              onTap: () => ran++,
            ),
            const AppMenuItem.separator(),
            const AppMenuItem(
              label: 'إلغاء الطلبية',
              danger: true,
              onTap: null,
              disabledReason: 'لا يُلغى بعد التأكيد',
            ),
          ],
        );
      }));

      await tester.tap(find.text('افتح'));
      await tester.pumpAndSettle();

      expect(find.text('خيارات الطلب'), findsOneWidget);
      expect(find.text('Ctrl+M'), findsOneWidget);
      // المعطَّل حاضر — لا يختفي فيُفقِد اليدَ موضعه.
      expect(find.text('إلغاء الطلبية'), findsOneWidget);

      await tester.tap(find.text('إلغاء الطلبية'));
      await tester.pumpAndSettle();
      expect(ran, 0, reason: 'المعطَّل لا يُنفَّذ');

      await tester.tap(find.text('مراسلة الصيدلية'));
      await tester.pumpAndSettle();
      expect(ran, 1);
      // القائمة تُغلق بعد الاختيار.
      expect(find.text('خيارات الطلب'), findsNothing);
    });

    testWidgets('المعطَّل يقول سببَه في تلميح', (tester) async {
      _unmountAfter(tester);
      await tester.pumpWidget(_host((context) {
        showAppMenu(
          context,
          position: const Offset(200, 200),
          items: const [
            AppMenuItem(
              label: 'تعديل',
              onTap: null,
              disabledReason: 'لا يُعدَّل بعد الشحن',
            ),
          ],
        );
      }));

      await tester.tap(find.text('افتح'));
      await tester.pumpAndSettle();

      final tip = tester.widget<Tooltip>(
        find.ancestor(of: find.text('تعديل'), matching: find.byType(Tooltip)),
      );
      expect(tip.message, 'لا يُعدَّل بعد الشحن');
    });
  });

  group('showAppSidePanel', () {
    testWidgets('ينزلق بترويسته و Esc يُغلقه', (tester) async {
      _unmountAfter(tester);
      await tester.pumpWidget(_host((context) {
        showAppSidePanel<void>(
          context,
          title: 'تصفية بالشركة',
          subtitle: 'من أصناف مستودعك',
          builder: (_) => const Center(child: Text('المحتوى')),
        );
      }));

      await tester.tap(find.text('افتح'));
      await tester.pumpAndSettle();

      expect(find.text('تصفية بالشركة'), findsOneWidget);
      expect(find.text('من أصناف مستودعك'), findsOneWidget);
      expect(find.text('المحتوى'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('تصفية بالشركة'), findsNothing);
    });
  });
}
