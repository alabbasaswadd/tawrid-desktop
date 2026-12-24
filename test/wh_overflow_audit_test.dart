// حارسُ فيضِ التخطيط على مقاسات سطح المكتب الحقيقية.
//
// التشغيل الفعليّ أظهر سبعَ حالاتِ فيضٍ لا يكشفها التحليل ولا تُسقط
// الاختبارات الأخرى — تظهر شريطاً مخطَّطاً بالأصفر والأسود على الحافّة.
// هذا الملف يُعيد إنتاجها بمقاسٍ ونسبةِ بكسلٍ كاللذين عليهما الجهاز،
// ويسمّي الودجت المسؤول.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:tawrid_app/app/router/router.dart';
import 'package:tawrid_app/app/router/routes.dart';
import 'package:tawrid_app/app/theme/app_theme.dart';
import 'package:tawrid_app/core/session/pharmacy_session.dart';
import 'package:tawrid_app/core/session/session_state.dart';
import 'package:tawrid_app/core/session/warehouse_session.dart';

class _AuthedWh extends WarehouseSessionNotifier {
  @override
  Future<WarehouseSessionState> build() async =>
      const WarehouseSessionAuthenticated(
        token: 't',
        warehouseUserId: 'u1',
        warehouseId: 'w1',
      );
}

class _NoPh extends PharmacySessionNotifier {
  @override
  Future<SessionState> build() async => const SessionUnauthenticated();
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  /// يجمع كلّ أخطاء التخطيط بدل أن يكتفي بأوّلها.
  late List<String> errors;
  late void Function(FlutterErrorDetails)? previous;

  setUp(() {
    // بلا هذا يتعلّق `SharedPreferences.getInstance()` في الاختبار،
    // فيحفظ الشريطُ الجانبي حالةَ طيّه عبر التفضيلات.
    SharedPreferences.setMockInitialValues({});
    errors = [];
    previous = FlutterError.onError;
    FlutterError.onError = (details) {
      final text = details.exceptionAsString();
      if (text.contains('overflowed')) {
        final where = details.library ?? '';
        errors.add('$text  [$where]\n${details.context}');
      }
    };
  });

  tearDown(() => FlutterError.onError = previous);

  /// نافذةُ الجهاز الفعلي: ١٧٠٠×١٠٠٠ بتكبير ١٢٥٪.
  Future<GoRouter> pump(
    WidgetTester tester, {
    Size size = const Size(1700, 1000),
    double dpr = 1.25,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = dpr;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(overrides: [
      warehouseSessionProvider.overrideWith(_AuthedWh.new),
      pharmacySessionProvider.overrideWith(_NoPh.new),
    ]);
    addTearDown(container.dispose);

    final router = container.read(routerProvider);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: AppTheme.light,
        routerConfig: router,
        locale: const Locale('ar'),
        builder: (context, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child!,
        ),
      ),
    ));
    await _settle(tester);
    return router;
  }

  const routes = <String, String>{
    'الرئيسية': TRoutes.whHome,
    'الطلبات': TRoutes.whOrders,
    'العروض': TRoutes.whOffers,
    'أدويتي': TRoutes.whMedicines,
    'الرسائل': TRoutes.whConversations,
    'حسابي': TRoutes.whMore,
  };

  // مقاساتٌ مرّت بها النافذة فعلاً أثناء التشغيل — والفيضُ ظهر في
  // بعضها لا كلّها، فالمسحُ على مقاسٍ واحد يُخفيه.
  const sizes = <String, Size>{
    'أدنى مقاس': Size(1024, 700),
    'متوسّط': Size(1280, 820),
    'عريض': Size(1400, 860),
    'ملء الشاشة': Size(1920, 1030),
  };

  for (final size in sizes.entries) {
    for (final route in routes.entries) {
      testWidgets('لا فيضَ في ${route.key} — ${size.key}', (tester) async {
        final router = await pump(tester, size: size.value);
        router.go(route.value);
        await _settle(tester);

        expect(
          errors,
          isEmpty,
          reason: 'فيضٌ في ${route.key} عند ${size.key} '
              '(${size.value.width.toInt()}x${size.value.height.toInt()}):'
              '\n${errors.join('\n---\n')}',
        );
      });
    }
  }
}
