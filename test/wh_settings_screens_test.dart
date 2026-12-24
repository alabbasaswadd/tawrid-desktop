// شاشاتُ الإعدادات التي تفتحها «حسابي» بعد ترحيلها.
//
// ثلاثةُ أشياءَ تُختبَر: أن لكلٍّ منها طريقَ عودة، وأن اصطلاحاتِ
// الهاتف رحلت (شريطُ Material، وزرُّ الحفظ العريض، والسحبُ للتحديث)،
// وأن الحفظَ لا يُرسل ما لم يتغيّر شيء.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tawrid_app/app/theme/app_theme.dart';
import 'package:tawrid_app/features/notifications/notification_settings_page.dart';
import 'package:tawrid_app/features/wh_more/wh_order_settings_page.dart';
import 'package:tawrid_app/models/notification_models.dart';
import 'package:tawrid_app/repositories/notification_repository.dart';
import 'package:tawrid_app/repositories/warehouse_settings_repository.dart';
import 'package:tawrid_app/shared/ui/ui.dart';

/// المحدِّدُ بالتلميح الجزئي — الزرُّ يُلحق اختصارَه بتلميحه.
Finder _byTip(String part) => find.byWidgetPredicate(
      (w) => w is Tooltip && (w.message ?? '').contains(part),
    );

// ─────────────────────────────────────────────────────────────────────
// إعدادات الطلبيات
// ─────────────────────────────────────────────────────────────────────

class _FakeSettings implements WarehouseSettingsRepository {
  final double? amount = 100000;
  final String currency = 'SYP';
  int updates = 0;
  double? lastAmount;

  @override
  Future<WarehouseSettings> get() async => WarehouseSettings(
        minimumOrderAmount: amount,
        pricingCurrency: currency,
      );

  @override
  Future<WarehouseSettings> update({
    double? minimumOrderAmount,
    String? pricingCurrency,
  }) async {
    updates++;
    lastAmount = minimumOrderAmount;
    return WarehouseSettings(
      minimumOrderAmount: minimumOrderAmount,
      pricingCurrency: pricingCurrency ?? currency,
    );
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Future<_FakeSettings> _pumpOrders(
  WidgetTester tester, {
  _FakeSettings? repo,
  Size size = const Size(1400, 1000),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final r = repo ?? _FakeSettings();
  await tester.pumpWidget(ProviderScope(
    overrides: [warehouseSettingsRepositoryProvider.overrideWithValue(r)],
    child: MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: AppShortcuts(
          sectionCount: 6,
          onGoSection: (_) {},
          child: const WhOrderSettingsPage(),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return r;
}

// ─────────────────────────────────────────────────────────────────────
// إعدادات الإشعارات
// ─────────────────────────────────────────────────────────────────────

NotificationSetting _setting(
  int code,
  String label, {
  bool configurable = true,
}) =>
    NotificationSetting(
      typeCode: code,
      code: 'C$code',
      label: label,
      description: 'وصفُ $label',
      pushEnabled: true,
      configurable: configurable,
    );

class _FakeNotif implements NotificationRepository {
  @override
  Future<List<NotificationSetting>> getSettings() async => [
        _setting(1, 'طلبيةٌ جديدة'),
        _setting(2, 'رسالةٌ من صيدلية'),
        _setting(3, 'إشعارُ نظام', configurable: false),
      ];

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Future<void> _pumpNotif(
  WidgetTester tester, {
  Size size = const Size(1400, 1000),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [whNotificationRepositoryProvider.overrideWithValue(_FakeNotif())],
    child: MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: AppShortcuts(
          sectionCount: 6,
          onGoSection: (_) {},
          child: const NotificationSettingsPage(isWarehouse: true),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  group('إعدادات الطلبيات', () {
    testWidgets('شريطُ أوامرٍ بمحطّةِ عودة', (tester) async {
      await _pumpOrders(tester);

      expect(find.byType(AppCommandBar), findsOneWidget);
      expect(find.byType(InnerTopBar), findsNothing);
      expect(_byTip('رجوع إلى حسابي'), findsOneWidget);
    });

    testWidgets('زرُّ الحفظ العريضُ أسفلَ الشاشة رحل', (tester) async {
      await _pumpOrders(tester);

      // صار إجراءً في الشريط.
      expect(find.byType(AppButton), findsNothing);
      expect(
        find.widgetWithText(AppToolbarButton, 'حفظ'),
        findsOneWidget,
      );
    });

    testWidgets('الحفظُ نائمٌ ما لم يتغيّر شيء', (tester) async {
      await _pumpOrders(tester);

      final btn = tester.widget<AppToolbarButton>(
        find.widgetWithText(AppToolbarButton, 'حفظ'),
      );
      expect(btn.onPressed, isNull, reason: 'لا تغييرات بعد');
      expect(find.text('تغييراتٌ لم تُحفظ'), findsNothing);
    });

    testWidgets('تعديلُ المبلغ يوقظ الحفظ ويُظهر شارةَ التغيير',
        (tester) async {
      await _pumpOrders(tester);

      await tester.enterText(find.byType(TextFormField).first, '250000');
      await tester.pumpAndSettle();

      final btn = tester.widget<AppToolbarButton>(
        find.widgetWithText(AppToolbarButton, 'حفظ'),
      );
      expect(btn.onPressed, isNotNull);
      expect(find.text('تغييراتٌ لم تُحفظ'), findsOneWidget);
    });

    testWidgets('Ctrl+S يحفظ ما تغيّر — ولا يُرسل ما لم يتغيّر',
        (tester) async {
      final repo = await _pumpOrders(tester);

      // بلا تغييرٍ: الاختصارُ لا يُرسل شيئاً.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
      await tester.pumpAndSettle();
      expect(repo.updates, 0);

      await tester.enterText(find.byType(TextFormField).first, '250000');
      await tester.pumpAndSettle();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
      await tester.pumpAndSettle();

      expect(repo.updates, 1);
      expect(repo.lastAmount, 250000);
    });

    testWidgets('كلُّ إعدادٍ يحمل شرحَه', (tester) async {
      await _pumpOrders(tester);

      expect(find.text('عملة التسعير'), findsWidgets);
      expect(find.text('الحدّ الأدنى للطلبية'), findsOneWidget);
      expect(find.textContaining('اتركه فارغاً لقبول أيِّ قيمة'),
          findsOneWidget);
    });
  });

  group('إعدادات الإشعارات', () {
    testWidgets('شريطُ أوامرٍ بمحطّةِ عودة، بلا سحبٍ للتحديث',
        (tester) async {
      await _pumpNotif(tester);

      expect(find.byType(AppCommandBar), findsOneWidget);
      expect(find.byType(AppBar), findsNothing);
      expect(find.byType(RefreshIndicator), findsNothing);
      expect(_byTip('رجوع إلى حسابي'), findsOneWidget);
    });

    testWidgets('المفاتيحُ تظهر، وإشعارُ النظام معطَّل', (tester) async {
      await _pumpNotif(tester);

      expect(find.text('طلبيةٌ جديدة'), findsOneWidget);
      expect(find.text('إشعارُ نظام'), findsOneWidget);

      // ثلاثةٌ من كتالوج الخادم، ورابعٌ محلّيٌّ لنغمة الوصول.
      final switches = tester.widgetList<Switch>(find.byType(Switch)).toList();
      expect(switches.length, 4);
      expect(switches.where((s) => s.onChanged == null).length, 1,
          reason: 'إشعارُ النظام لا يُعطَّل');
      expect(find.text('نغمة عند وصول رسالة'), findsOneWidget);
    });
  });

  // الشاشتان شبكتان، والشرحُ فيهما إلى جانب حقله.
  for (final w in <double>[700, 900, 1200, 1920]) {
    testWidgets('لا فيضَ في إعدادات الطلبيات عند ${w.toInt()}', (tester) async {
      final overflows = <String>[];
      final prev = FlutterError.onError;
      FlutterError.onError = (d) {
        if (d.exceptionAsString().contains('overflowed')) {
          overflows.add(d.exceptionAsString());
        } else {
          prev?.call(d);
        }
      };
      await _pumpOrders(tester, size: Size(w, 1200));
      FlutterError.onError = prev;
      expect(overflows, isEmpty, reason: overflows.take(2).join(' | '));
    });

    testWidgets('لا فيضَ في إعدادات الإشعارات عند ${w.toInt()}',
        (tester) async {
      final overflows = <String>[];
      final prev = FlutterError.onError;
      FlutterError.onError = (d) {
        if (d.exceptionAsString().contains('overflowed')) {
          overflows.add(d.exceptionAsString());
        } else {
          prev?.call(d);
        }
      };
      await _pumpNotif(tester, size: Size(w, 1200));
      FlutterError.onError = prev;
      expect(overflows, isEmpty, reason: overflows.take(2).join(' | '));
    });
  }
}
