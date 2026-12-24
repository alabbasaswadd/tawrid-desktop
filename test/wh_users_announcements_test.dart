// الموظّفون والإعلانات بعد ترحيلهما (المرحلة ٤):
// جدولٌ يُفرَز، والزرُّ الطافي صار زرّاً أساسياً في شريط الأوامر.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tawrid_app/app/theme/app_theme.dart';
import 'package:tawrid_app/features/wh_announcements/wh_announcements_page.dart';
import 'package:tawrid_app/features/wh_users/wh_users_page.dart';
import 'package:tawrid_app/models/announcement_models.dart';
import 'package:tawrid_app/models/enums.dart';
import 'package:tawrid_app/models/warehouse_auth_models.dart';
import 'package:tawrid_app/models/warehouse_user_models.dart';
import 'package:tawrid_app/repositories/announcement_repository.dart';
import 'package:tawrid_app/repositories/warehouse_profile_repository.dart';
import 'package:tawrid_app/repositories/warehouse_user_repository.dart';
import 'package:tawrid_app/shared/ui/ui.dart';
import 'package:tawrid_app/shared/utils/money.dart';

// ── الموظّفون ────────────────────────────────────────────────────────

WarehouseUser _user(
  String id,
  String first,
  String last, {
  WarehouseUserRole role = WarehouseUserRole.staff,
  bool active = true,
}) =>
    WarehouseUser(
      id: id,
      firstName: first,
      lastName: last,
      userName: 'u$id',
      email: '$id@x.sy',
      phone: '09911111$id',
      role: role,
      isActive: active,
      createdOn: DateTime(2026, 1, 1),
    );

final _users = [
  _user('1', 'سامر', 'الحلبي', role: WarehouseUserRole.admin),
  _user('2', 'نور', 'العلي'),
  _user('3', 'زيد', 'الخطيب', active: false),
];

WarehouseMe _me() => WarehouseMe(
      warehouseUserId: '1',
      warehouseId: 'w1',
      firstName: 'سامر',
      lastName: 'الحلبي',
      userName: 'u1',
      email: '1@x.sy',
      phone: '0991',
      role: WarehouseUserRole.admin,
      warehouseName: 'مستودعي',
      warehouseCode: 'W-1',
      city: 'دمشق',
      governorate: 'دمشق',
    );

class _FakeUsers implements WarehouseUserRepository {
  int calls = 0;

  @override
  Future<List<WarehouseUser>> getUsers() async {
    calls++;
    return _users;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

// ── الإعلانات ────────────────────────────────────────────────────────

final _anns = [
  WarehouseAnnouncement(
    id: 'a1',
    title: 'خصم المضادات',
    body: 'على كامل صنف المضادات الحيوية',
    discountType: 1,
    discountValue: 15,
    validUntil: DateTime(2027, 6, 1),
    isActive: true,
    createdOn: DateTime(2026, 12, 1),
  ),
  WarehouseAnnouncement(
    id: 'a2',
    title: 'عرض الشتاء',
    discountType: 2,
    discountValue: 5000,
    validUntil: DateTime(2026, 1, 1),
    isActive: true,
    createdOn: DateTime(2025, 12, 1),
  ),
];

class _FakeAnns implements AnnouncementRepository {
  @override
  Future<List<WarehouseAnnouncement>> getMyAnnouncements() async => _anns;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

// ── المشترك ──────────────────────────────────────────────────────────

Future<void> _pump(
  WidgetTester tester,
  Widget page, {
  // النوعُ يُستنتَج بـcast من بارامتر ProviderScope نفسه.
  List<Object> overrides = const [],
  Size size = const Size(1400, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: overrides.cast(),
    child: MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: AppShortcuts(
          sectionCount: 5,
          onGoSection: (_) {},
          child: page,
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

/// المحدِّدُ بالتلميح الجزئي — الزرُّ يُلحق اختصارَه بتلميحه.
Finder _byTip(String part) => find.byWidgetPredicate(
      (w) => w is Tooltip && (w.message ?? '').contains(part),
    );

void main() {
  group('الموظّفون', () {
    List<Object> overrides(_FakeUsers repo) => [
          warehouseUserRepositoryProvider.overrideWithValue(repo),
          warehouseMeProvider.overrideWith((ref) async => _me()),
        ];

    testWidgets('لها محطّةُ عودةٍ إلى «حسابي»', (tester) async {
      // تُدفَع من «حسابي»، فبلا محطّةٍ لا طريقَ للعودة إلا الشجرةُ
      // الجانبية — وهي تنقل إلى قسمٍ آخرَ لا ترجع.
      await _pump(tester, const WhUsersPage(),
          overrides: overrides(_FakeUsers()));
      expect(_byTip('رجوع إلى حسابي'), findsOneWidget);
    });

    testWidgets('الزرُّ الطافي صعد، والجدولُ بأعمدته', (tester) async {
      await _pump(tester, const WhUsersPage(),
          overrides: overrides(_FakeUsers()));

      expect(find.byType(AppCommandBar), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.text('موظّف جديد'), findsOneWidget);

      for (final h in ['الموظّف', 'الهاتف', 'الرتبة', 'الحالة']) {
        expect(find.text(h), findsOneWidget, reason: 'عمود $h');
      }
      expect(find.text('سامر الحلبي'), findsOneWidget);
      expect(find.text('@u2'), findsOneWidget, reason: 'اسمُ الدخول سطرٌ ثانٍ');
    });

    testWidgets('الموقوفُ يُعرَف من شارته', (tester) async {
      await _pump(tester, const WhUsersPage(),
          overrides: overrides(_FakeUsers()));

      expect(find.text('موقوف'), findsOneWidget);
      expect(find.text('فعّال'), findsNWidgets(2));
    });

    testWidgets('قواعدُ الخادم تذييلُ الجدول', (tester) async {
      await _pump(tester, const WhUsersPage(),
          overrides: overrides(_FakeUsers()));

      expect(find.textContaining('لا يمكنك إيقاف حسابك بنفسك'),
          findsOneWidget);
    });

    testWidgets('F5 يُعيد الجلب', (tester) async {
      final repo = _FakeUsers();
      await _pump(tester, const WhUsersPage(), overrides: overrides(repo));
      expect(repo.calls, 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.f5);
      await tester.pumpAndSettle();
      expect(repo.calls, 2);
    });
  });

  group('الإعلانات', () {
    final overrides = [
      announcementRepositoryProvider.overrideWithValue(_FakeAnns()),
    ];

    testWidgets('لها محطّةُ عودةٍ إلى «حسابي»', (tester) async {
      await _pump(tester, const WhAnnouncementsPage(), overrides: overrides);
      expect(_byTip('رجوع إلى حسابي'), findsOneWidget);
    });

    testWidgets('شريطُ أوامرٍ بزرٍّ أساسيّ لا زرٌّ طافٍ', (tester) async {
      await _pump(tester, const WhAnnouncementsPage(), overrides: overrides);

      expect(find.byType(AppCommandBar), findsOneWidget);
      expect(find.byType(InnerTopBar), findsNothing);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.text('إعلان جديد'), findsOneWidget);
    });

    testWidgets('جدولٌ يُفرّق النسبةَ عن المبلغ والمنتهيَ عن الساري',
        (tester) async {
      await _pump(tester, const WhAnnouncementsPage(), overrides: overrides);

      expect(find.text('خصم المضادات'), findsOneWidget);
      // discountType ١ نسبة، وما عداه مبلغ.
      expect(find.text('15٪'), findsOneWidget);
      // المبلغُ يُصاغ بفاصلة الآلاف — نفسُ الدالّة لا نصٌّ مكتوبٌ بيد.
      expect(find.text(formatQuantity(5000)), findsOneWidget);
      expect(find.text('منتهٍ'), findsOneWidget);
      expect(find.text('سارٍ'), findsOneWidget);
    });
  });
}
