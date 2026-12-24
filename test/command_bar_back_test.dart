// زرُّ الرجوع في شريط الأوامر.
//
// لا يكفي أن يُرسَم: الاختبارُ يضغطه ويتحقّق أن الشاشة رجعت فعلاً.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tawrid_app/app/theme/app_theme.dart';
import 'package:tawrid_app/shared/ui/ui.dart';

/// هيكلٌ كهيكل البرنامج: الاختصاراتُ فوق ملّاحٍ داخلي، والشاشاتُ
/// المدفوعة تعيش داخله — لا إلى جانبه.
///
/// والبناءُ هكذا لأن الاختصارَ لا يبلغ ما ليس في ذُرّيته.
Widget _app({required List<Crumb> Function(BuildContext) crumbs}) => MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: AppShortcuts(
          sectionCount: 6,
          onGoSection: (_) {},
          child: Navigator(
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (inner) => Scaffold(
                          appBar: AppCommandBar(crumbs: crumbs(inner)),
                          body: const AppScreenIntents(
                            child: Center(child: Text('الشاشة الثانية')),
                          ),
                        ),
                      ),
                    ),
                    child: const Text('ادخل'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

/// التلميحُ يحمل الاختصارَ ملحقاً به، فالمطابقةُ بالاحتواء لا بالتطابق.
Finder _byTip(String part) => find.byWidgetPredicate(
      (w) => w is Tooltip && (w.message ?? '').contains(part),
    );

/// شاشةٌ مدفوعةٌ على الملّاح الجذر — إلى جانب الهيكل لا تحته.
///
/// هكذا يعيش «الملف الشخصي» في البرنامج: لا شريطَ تنقّلٍ خلفه، ولا
/// اختصاراتُ الهيكل فوقه.
Widget _rootPushed({required List<Crumb> Function(BuildContext) crumbs}) =>
    MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (inner) => Scaffold(
                      appBar: AppCommandBar(crumbs: crumbs(inner)),
                      body: const AppScreenIntents(
                        child: Center(child: Text('الشاشة الثانية')),
                      ),
                    ),
                  ),
                ),
                child: const Text('ادخل'),
              ),
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets('محطّةٌ واحدة: زرُّ رجوعٍ يرجع بنقرةٍ واحدة', (tester) async {
    await tester.pumpWidget(_app(
      crumbs: (inner) => [
        Crumb('حسابي', onTap: () => Navigator.of(inner).maybePop()),
        const Crumb('الملف الشخصي'),
      ],
    ));

    await tester.tap(find.text('ادخل'));
    await tester.pumpAndSettle();
    expect(find.text('الشاشة الثانية'), findsOneWidget);

    // لا قائمةَ تُفتح — الزرُّ نفسُه يرجع.
    await tester.tap(_byTip('رجوع إلى حسابي'));
    await tester.pumpAndSettle();

    expect(find.text('الشاشة الثانية'), findsNothing);
    expect(find.text('ادخل'), findsOneWidget);
  });

  testWidgets('Alt+← يرجع كذلك', (tester) async {
    await tester.pumpWidget(_app(
      crumbs: (inner) => [
        Crumb('حسابي', onTap: () => Navigator.of(inner).maybePop()),
        const Crumb('الملف الشخصي'),
      ],
    ));

    await tester.tap(find.text('ادخل'));
    await tester.pumpAndSettle();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.alt);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.alt);
    await tester.pumpAndSettle();

    expect(find.text('الشاشة الثانية'), findsNothing);
  });

  testWidgets('بلا محطّةٍ سابقة: لا زرَّ رجوع', (tester) async {
    await tester.pumpWidget(_app(
      crumbs: (_) => [const Crumb('الطلبات الواردة')],
    ));

    await tester.tap(find.text('ادخل'));
    await tester.pumpAndSettle();

    expect(find.text('الطلبات الواردة'), findsOneWidget);
    expect(_byTip('رجوع إلى'), findsNothing);
  });

  testWidgets('محطّتان فأكثر: قائمةٌ تُفتح ويُختار منها', (tester) async {
    await tester.pumpWidget(_app(
      crumbs: (inner) => [
        Crumb('الرئيسية', onTap: () {}),
        Crumb('أدويتي', onTap: () => Navigator.of(inner).maybePop()),
        const Crumb('الكتالوج العام'),
      ],
    ));

    await tester.tap(find.text('ادخل'));
    await tester.pumpAndSettle();

    await tester.tap(_byTip('المسار — الرئيسية › أدويتي'));
    await tester.pumpAndSettle();

    // المحطّتان في القائمة.
    expect(find.text('الرئيسية'), findsOneWidget);
    expect(find.text('أدويتي'), findsOneWidget);

    await tester.tap(find.text('أدويتي'));
    await tester.pumpAndSettle();
    expect(find.text('الكتالوج العام'), findsNothing);
  });

  testWidgets('Alt+← يرجع من شاشةٍ خارج الهيكل', (tester) async {
    // الملف الشخصي يُدفَع على الملّاح الجذر، فلا اختصاراتِ هيكلٍ فوقه.
    // وكان المفتاحُ هناك صامتاً.
    await tester.pumpWidget(_rootPushed(
      crumbs: (inner) => [
        Crumb('حسابي', onTap: () => Navigator.of(inner).maybePop()),
        const Crumb('الملف الشخصي'),
      ],
    ));

    await tester.tap(find.text('ادخل'));
    await tester.pumpAndSettle();
    expect(find.text('الشاشة الثانية'), findsOneWidget);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.alt);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.alt);
    await tester.pumpAndSettle();

    expect(find.text('الشاشة الثانية'), findsNothing);
    expect(find.text('ادخل'), findsOneWidget);
  });
}
