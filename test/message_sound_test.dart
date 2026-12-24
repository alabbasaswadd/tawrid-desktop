// نغمةُ وصول الرسالة وإعدادُها.
//
// النغمةُ نفسها صوتُ نظام، فلا تُختبَر بالسماع — يُختبَر متى تُطلَب
// ومتى لا تُطلَب.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:tawrid_app/app/theme/app_theme.dart';
import 'package:tawrid_app/core/notifications/message_sound.dart';
import 'package:tawrid_app/core/realtime/conversation_hub.dart';
import 'package:tawrid_app/features/notifications/notification_settings_page.dart';
import 'package:tawrid_app/models/conversation_models.dart';
import 'package:tawrid_app/models/notification_models.dart';
import 'package:tawrid_app/repositories/notification_repository.dart';
import 'package:tawrid_app/shared/ui/ui.dart';

/// قناةٌ نضخّ فيها الواردَ بأيدينا — بلا خادم.
class _FakeHub extends ConversationHub {
  final _ctrl = StreamController<IncomingMessage>.broadcast();

  @override
  Stream<IncomingMessage> get messages => _ctrl.stream;

  void deliver({required bool fromMe}) => _ctrl.add(
        IncomingMessage(
          conversationId: 'c1',
          message: ConversationMessage(
            id: 'm${DateTime(2026).microsecondsSinceEpoch}${fromMe ? 'a' : 'b'}',
            content: 'مرحباً',
            isFromMe: fromMe,
            senderName: 'صيدلية',
            createdAt: DateTime(2026, 12, 25),
          ),
        ),
      );
}

class _FakeNotif implements NotificationRepository {
  @override
  Future<List<NotificationSetting>> getSettings() async => const [];

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('المستمع', () {
    /// يبني حاوياً حيّاً للمستمع ويردّ عدّادَ النغمات.
    (ProviderContainer, List<int>) build({bool? soundOn}) {
      final tones = <int>[];
      final container = ProviderContainer(
        overrides: [
          conversationHubProvider.overrideWithValue(_FakeHub()),
          tonePlayerProvider.overrideWithValue(() => tones.add(1)),
        ],
      );
      if (soundOn != null) {
        container.read(messageSoundProvider.notifier).set(soundOn);
      }
      // قراءةُ المزوّد تُبقيه حيّاً — كما يفعل الهيكل.
      container.read(messageSoundListenerProvider);
      return (container, tones);
    }

    test('الواردةُ تُنغَّم', () async {
      final (container, tones) = build();
      addTearDown(container.dispose);

      final hub = container.read(conversationHubProvider) as _FakeHub;
      hub.deliver(fromMe: false);
      await Future<void>.delayed(Duration.zero);

      expect(tones.length, 1);
    });

    test('رسالتي أنا لا تُنغَّم', () async {
      // تعود عبر القناة لتظهر على بقيّة أجهزتي — ولستُ أنتظر تنبيهاً
      // لما كتبتُه بيدي.
      final (container, tones) = build();
      addTearDown(container.dispose);

      final hub = container.read(conversationHubProvider) as _FakeHub;
      hub.deliver(fromMe: true);
      await Future<void>.delayed(Duration.zero);

      expect(tones, isEmpty);
    });

    test('الإعدادُ مُطفأً يُسكتها', () async {
      final (container, tones) = build(soundOn: false);
      addTearDown(container.dispose);

      final hub = container.read(conversationHubProvider) as _FakeHub;
      hub.deliver(fromMe: false);
      await Future<void>.delayed(Duration.zero);

      expect(tones, isEmpty);
    });

    test('مُفعَّلٌ افتراضياً', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(messageSoundProvider), isTrue);
    });

    test('الإعدادُ يُحفَظ', () async {
      SharedPreferences.setMockInitialValues({});
      final a = ProviderContainer();
      await a.read(messageSoundProvider.notifier).set(false);
      a.dispose();

      // جلسةٌ جديدة تقرأ ما حُفظ.
      final b = ProviderContainer();
      addTearDown(b.dispose);
      b.read(messageSoundProvider);
      await Future<void>.delayed(Duration.zero);
      expect(b.read(messageSoundProvider), isFalse);
    });
  });

  group('مفتاحُه في إعدادات الإشعارات', () {
    testWidgets('حاضرٌ ويُبدّل', (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final container = ProviderContainer(overrides: [
        whNotificationRepositoryProvider.overrideWithValue(_FakeNotif()),
      ]);
      addTearDown(container.dispose);

      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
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

      // الكتالوجُ خالٍ من الخادم — والمفتاحُ المحلّيُّ يبقى.
      expect(find.text('نغمة عند وصول رسالة'), findsOneWidget);
      expect(find.text('لا أنواع إشعارات متاحة لهذا الحساب'), findsOneWidget);
      // يقول إنه لا يسافر مع الحساب.
      expect(find.text('إعدادُ هذا الجهاز وحده'), findsOneWidget);

      expect(container.read(messageSoundProvider), isTrue);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(container.read(messageSoundProvider), isFalse);
    });
  });
}
