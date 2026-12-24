// صندوق الإشعارات بعد ترحيله.
//
// شريطُ أوامرٍ بمحطّةِ عودة، وشرائحُ المشروع لا شرائحُ Material،
// وشبكةٌ من عمودين متى اتّسعت — لا خيطٌ وسط فراغ.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tawrid_app/app/theme/app_theme.dart';
import 'package:tawrid_app/features/notifications/notifications_page.dart';
import 'package:tawrid_app/models/notification_models.dart';
import 'package:tawrid_app/repositories/notification_repository.dart';
import 'package:tawrid_app/shared/ui/ui.dart';

AppNotification _n(String id, String title, {bool read = false}) =>
    AppNotification(
      id: id,
      type: NotificationType.supplyOrderCreated,
      typeCode: 1,
      title: title,
      body: 'تفاصيلُ $title',
      isRead: read,
      createdOn: DateTime(2026, 12, 25, 9),
    );

class _FakeRepo implements NotificationRepository {
  _FakeRepo(this.rows);
  final List<AppNotification> rows;
  int markAllCalls = 0;

  @override
  Future<List<AppNotification>> getNotifications({
    bool unreadOnly = false,
    int limit = 30,
    int offset = 0,
  }) async =>
      unreadOnly ? rows.where((n) => !n.isRead).toList() : rows;

  @override
  Future<int> markAllRead() async {
    markAllCalls++;
    return rows.where((n) => !n.isRead).length;
  }

  @override
  Future<int> getUnreadCount() async => rows.where((n) => !n.isRead).length;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// المحدِّدُ بالتلميح الجزئي — الزرُّ يُلحق اختصارَه بتلميحه.
Finder _byTip(String part) => find.byWidgetPredicate(
      (w) => w is Tooltip && (w.message ?? '').contains(part),
    );

Future<_FakeRepo> _pump(
  WidgetTester tester, {
  List<AppNotification>? rows,
  Size size = const Size(1500, 1000),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final repo = _FakeRepo(rows ??
      [
        _n('a', 'طلبية جديدة'),
        _n('b', 'طلب تسعير متاح'),
        _n('c', 'عرضُك قارب على الانتهاء', read: true),
      ]);

  await tester.pumpWidget(ProviderScope(
    overrides: [whNotificationRepositoryProvider.overrideWithValue(repo)],
    child: MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: AppShortcuts(
          sectionCount: 6,
          onGoSection: (_) {},
          child: const NotificationsPage(isWarehouse: true),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return repo;
}

void main() {
  testWidgets('شريطُ أوامرٍ بمحطّةِ عودة، بلا سحبٍ للتحديث', (tester) async {
    await _pump(tester);

    expect(find.byType(AppCommandBar), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
    expect(find.byType(RefreshIndicator), findsNothing);
    expect(_byTip('رجوع'), findsWidgets);
  });

  testWidgets('شرائحُ المشروع لا شرائحُ Material', (tester) async {
    await _pump(tester);

    expect(find.byType(AppFilterChip), findsNWidgets(2));
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.text('الكل'), findsOneWidget);
    expect(find.text('غير المقروء'), findsOneWidget);
  });

  testWidgets('غيرُ المقروء شارةٌ في الشريط', (tester) async {
    await _pump(tester);
    expect(find.text('2 غير مقروء'), findsOneWidget);
  });

  testWidgets('«تعليم الكل» ينام حين لا شيءَ يُعلَّم', (tester) async {
    await _pump(tester, rows: [_n('x', 'قديم', read: true)]);

    final btn = tester.widget<AppToolbarButton>(
      find.widgetWithText(AppToolbarButton, 'تعليم الكل كمقروء'),
    );
    expect(btn.onPressed, isNull);
    expect(btn.tooltip, 'لا إشعاراتٍ غير مقروءة');
  });

  testWidgets('«تعليم الكل» يستيقظ ويعمل', (tester) async {
    final repo = await _pump(tester);

    final btn = tester.widget<AppToolbarButton>(
      find.widgetWithText(AppToolbarButton, 'تعليم الكل كمقروء'),
    );
    expect(btn.onPressed, isNotNull);

    await tester.tap(find.widgetWithText(AppToolbarButton, 'تعليم الكل كمقروء'));
    await tester.pumpAndSettle();
    expect(repo.markAllCalls, 1);
  });

  testWidgets('شريحةُ «غير المقروء» تُصفّي', (tester) async {
    await _pump(tester);
    expect(find.text('عرضُك قارب على الانتهاء'), findsOneWidget);

    await tester.tap(find.text('غير المقروء'));
    await tester.pumpAndSettle();

    expect(find.text('عرضُك قارب على الانتهاء'), findsNothing);
    expect(find.text('طلبية جديدة'), findsOneWidget);
  });

  testWidgets('عريضاً: عمودان', (tester) async {
    await _pump(tester);

    final a = tester.getTopLeft(find.text('طلبية جديدة'));
    final b = tester.getTopLeft(find.text('طلب تسعير متاح'));

    // جنباً إلى جنب — لا تحت بعضهما.
    expect((a.dy - b.dy).abs() < 4, isTrue,
        reason: 'في السطر نفسه');
    expect(a.dx == b.dx, isFalse);
  });

  testWidgets('ضيّقاً: عمودٌ واحد', (tester) async {
    await _pump(tester, size: const Size(900, 1000));

    final a = tester.getTopLeft(find.text('طلبية جديدة'));
    final b = tester.getTopLeft(find.text('طلب تسعير متاح'));

    expect(a.dy, lessThan(b.dy));
  });

  testWidgets('بلا إشعاراتٍ تقول ذلك', (tester) async {
    await _pump(tester, rows: []);
    expect(find.textContaining('لا إشعارات بعد'), findsOneWidget);
  });

  for (final w in <double>[700, 1040, 1500, 1920]) {
    testWidgets('لا فيضَ عند ${w.toInt()} بكسل', (tester) async {
      final overflows = <String>[];
      final prev = FlutterError.onError;
      FlutterError.onError = (d) {
        if (d.exceptionAsString().contains('overflowed')) {
          overflows.add(d.exceptionAsString());
        } else {
          prev?.call(d);
        }
      };

      await _pump(tester, size: Size(w, 1000));

      FlutterError.onError = prev;
      expect(overflows, isEmpty, reason: overflows.take(2).join(' | '));
    });
  }
}
