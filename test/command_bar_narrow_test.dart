// شريطُ الأوامر في لوحٍ ضيّق.
//
// لوحُ التفاصيل داخل التقسيم لا يزيد على نصف المحتوى، وتفاصيلُ الطلب
// تحمل خمسةَ إجراءات: فقّاعةُ المحادثة، وخيارات، وتصدير، والإجراء
// الأبرز، والتحديث. وكان الصفُّ يفيض فيظهر الشريطُ المخطَّط بالأصفر
// والأسود فوق شارة الحالة.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tawrid_app/app/theme/app_theme.dart';
import 'package:tawrid_app/shared/ui/ui.dart';

/// شريطٌ بإجراءات تفاصيل الطلب كاملةً.
PreferredSizeWidget _bar() => AppCommandBar(
      crumbs: [
        Crumb('الطلبات', onTap: () {}),
        const Crumb('طلب رقم SO-20261224-0001'),
      ],
      status: const StatusBadge(
        label: 'قيد التجهيز',
        tone: StatusTone.brand,
      ),
      showRefresh: true,
      onRefresh: () {},
      actions: [
        AppChatBubbleButton(tooltip: 'مراسلة الصيدلية', onPressed: () {}),
        AppToolbarButton(
          label: 'خيارات',
          icon: AppIcons.sliders,
          iconOnly: true,
          onPressed: () {},
        ),
        AppToolbarButton(
          label: 'تصدير',
          icon: AppIcons.fileText,
          onPressed: () {},
        ),
        AppToolbarButton(
          label: 'تأكيد الشحن',
          icon: AppIcons.check,
          primary: true,
          onPressed: () {},
        ),
      ],
    );

Future<List<String>> _pumpAt(WidgetTester tester, double width) async {
  final overflows = <String>[];
  final prev = FlutterError.onError;
  FlutterError.onError = (d) {
    if (d.exceptionAsString().contains('overflowed')) {
      overflows.add(d.exceptionAsString());
    } else {
      prev?.call(d);
    }
  };

  tester.view.physicalSize = Size(width, 700);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(appBar: _bar(), body: const SizedBox.expand()),
    ),
  ));
  await tester.pumpAndSettle();

  FlutterError.onError = prev;
  return overflows;
}

void main() {
  // عروضٌ حقيقية: لوحُ تفاصيلٍ ضيّق، ثم أوسع، ثم شاشةٌ كاملة.
  for (final w in <double>[420, 520, 640, 900, 1400]) {
    testWidgets('لا فيضَ عند ${w.toInt()} بكسل', (tester) async {
      final overflows = await _pumpAt(tester, w);
      expect(
        overflows,
        isEmpty,
        reason: 'فيضٌ عند ${w.toInt()}:\n${overflows.take(2).join('\n')}',
      );
    });
  }

  testWidgets('ضيّقاً تكتفي الأزرار بأيقوناتها', (tester) async {
    await _pumpAt(tester, 460);

    // الأيقوناتُ باقية…
    expect(
      find.byWidgetPredicate(
          (x) => x is AppIcon && x.icon == AppIcons.fileText),
      findsOneWidget,
    );
    // …والنصوصُ سقطت، فالتلميحُ يحملها.
    expect(find.text('تصدير'), findsNothing);
    expect(find.text('تأكيد الشحن'), findsNothing);
  });

  testWidgets('واسعاً تعود النصوص', (tester) async {
    await _pumpAt(tester, 1400);

    expect(find.text('تصدير'), findsOneWidget);
    expect(find.text('تأكيد الشحن'), findsOneWidget);
  });

  testWidgets('اسمُ الشاشة يُنقَّط ولا يفيض', (tester) async {
    await _pumpAt(tester, 520);

    final title = tester.widget<Text>(
      find.text('طلب رقم SO-20261224-0001'),
    );
    expect(title.overflow, TextOverflow.ellipsis);
  });
}
