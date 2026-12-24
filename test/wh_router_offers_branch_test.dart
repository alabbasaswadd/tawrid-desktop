// العروض صارت فرعاً في الهيكل (المرحلة ٤).
//
// يفحص هذا الملف ما لا يُكشف بالتحليل: أسبقيّةَ المطابقة بين
// `/wh/offers/create` و`/wh/offers/:offerId`، وبقاءَ الهيكل قائماً عند
// الانتقال إلى العروض وتفاصيلها.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:tawrid_app/app/router/router.dart';
import 'package:tawrid_app/app/router/routes.dart';
import 'package:tawrid_app/app/theme/app_theme.dart';
import 'package:tawrid_app/core/session/pharmacy_session.dart';
import 'package:tawrid_app/core/session/session_state.dart';
import 'package:tawrid_app/core/session/warehouse_session.dart';
import 'package:tawrid_app/features/wh_offers/wh_offers_page.dart';
import 'package:tawrid_app/shared/ui/ui.dart';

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

Future<GoRouter> _pumpApp(
  WidgetTester tester, {
  Size size = const Size(1500, 850),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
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

/// ضخّاتٌ محدودة بدل `pumpAndSettle`.
///
/// شاشةُ الإقلاع تحمل مؤشّرَ انتظارٍ دائمَ الحركة، فلا تهدأ الشجرةُ
/// أبداً و`pumpAndSettle` تنتهي بمهلة.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

/// الموضعُ الذي استقرّ عليه الموجِّه.
String _location(GoRouter r) =>
    r.routerDelegate.currentConfiguration.uri.toString();

void main() {
  testWidgets('«إنشاء عرض» لا يُبتلَع بـ:offerId', (tester) async {
    final router = await _pumpApp(tester);

    router.go(TRoutes.whCreateOffer);
    await _settle(tester);

    expect(_location(router), TRoutes.whCreateOffer);
    // لو طابقها `:offerId` لفُتحت شاشةُ تفاصيلٍ لعرضٍ اسمه «create».
    expect(find.byType(WhOffersPage), findsNothing);
  });

  testWidgets('العروض فرعٌ: الشريطُ الجانبي وشريطُ الحالة يبقيان',
      (tester) async {
    final router = await _pumpApp(tester);

    router.go(TRoutes.whOffers);
    await _settle(tester);

    expect(_location(router), TRoutes.whOffers);
    expect(find.byType(WhOffersPage), findsOneWidget);

    // جوهرُ التغيير: الهيكلُ لا يختفي كما كان.
    expect(find.byType(AppSideNav), findsOneWidget);
    expect(find.byType(AppStatusBar), findsOneWidget);
  });

  testWidgets('بندُ العروض في الشريط الجانبي يُبرَز حين تُفتح',
      (tester) async {
    final router = await _pumpApp(tester);

    router.go(TRoutes.whOffers);
    await _settle(tester);

    final nav = tester.widget<AppSideNav>(find.byType(AppSideNav));
    // فرعُ العروض ٥، وموضعُه في القائمة ٣ — والبندُ يحمل فرعَه لا موضعَه.
    expect(nav.currentIndex, 5);
    expect(nav.items[3].label, 'العروض');
    expect(nav.items[3].branch, 5);
  });

  testWidgets('تفاصيلُ العرض داخل الفرع — الهيكلُ باقٍ', (tester) async {
    final router = await _pumpApp(tester);

    router.go(TRoutes.whOfferDetail('abc123'));
    await _settle(tester);

    expect(_location(router), '/wh/offers/abc123');
    expect(find.byType(AppSideNav), findsOneWidget);
  });

  testWidgets('كلُّ بندٍ جانبيّ يفتح فرعَه', (tester) async {
    await _pumpApp(tester);

    final nav = tester.widget<AppSideNav>(find.byType(AppSideNav));
    final branches = nav.items.map((i) => i.branch).toList();

    // ستّةُ بنودٍ لستّة فروعٍ مختلفة، بلا تكرارٍ ولا فجوة.
    expect(branches, hasLength(6));
    expect(branches.toSet(), hasLength(6));
    expect(branches.whereType<int>().toList()..sort(), [0, 1, 2, 3, 4, 5]);
  });
}
