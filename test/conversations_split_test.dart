// الرسائل بعد ترحيلها (المرحلة ٤): تقسيمٌ دائم — القائمةُ تبقى
// والمحادثةُ تُرسَم بجانبها، فالانتقالُ بينها ليس رجوعاً ثم دخولاً.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tawrid_app/app/theme/app_theme.dart';
import 'package:tawrid_app/features/conversations/conversations_page.dart';
import 'package:tawrid_app/core/realtime/conversation_hub.dart';
import 'package:tawrid_app/models/conversation_models.dart';
import 'package:tawrid_app/repositories/conversation_repository.dart';
import 'package:tawrid_app/shared/ui/ui.dart';

Conversation _conv(String id, String name, {int unread = 0}) => Conversation(
      id: id,
      otherPartyId: 'p$id',
      otherPartyName: name,
      otherPartyType: 'pharmacy',
      lastMessageText: 'آخر رسالة في $name',
      unreadCount: unread,
      updatedAt: DateTime(2026, 12, 22, 10, 30),
    );

final _convs = [
  _conv('c1', 'صيدلية النور', unread: 2),
  _conv('c2', 'صيدلية الشام'),
  _conv('c3', 'صيدلية اليرموك'),
];

class _FakeConvRepo implements ConversationRepository {
  _FakeConvRepo(this.rows);
  final List<Conversation> rows;

  @override
  Future<List<Conversation>> getConversations() async => rows;

  @override
  Future<List<ConversationMessage>> getMessages(
    String conversationId, {
    DateTime? before,
    int take = 50,
  }) async =>
      [
        ConversationMessage(
          id: 'mine',
          content: 'متى تُجهَّز الطلبية؟',
          isFromMe: true,
          senderName: 'أنا',
          createdAt: DateTime(2026, 12, 25, 9),
        ),
      ];

  /// يناديه مزوّدُ عدّاد غير المقروء في الصدفة.
  @override
  Future<int> getUnreadCount() async =>
      rows.fold<int>(0, (sum, c) => sum + c.unreadCount);

  int markReads = 0;

  @override
  Future<void> markRead(String conversationId) async => markReads++;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

/// قناةٌ نضخّ فيها الواردَ بأيدينا — بلا خادم.
class _FakeHub extends ConversationHub {
  final _ctrl = StreamController<IncomingMessage>.broadcast();

  @override
  Stream<IncomingMessage> get messages => _ctrl.stream;

  void deliver(String conversationId, String text) => _ctrl.add(
        IncomingMessage(
          conversationId: conversationId,
          message: ConversationMessage(
            id: 'm-$text',
            content: text,
            isFromMe: false,
            senderName: 'صيدلية',
            createdAt: DateTime.now(),
          ),
        ),
      );
}

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(1500, 800),
  _FakeHub? hub,
  List<Conversation>? rows,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      whConversationRepositoryProvider
          .overrideWithValue(_FakeConvRepo(rows ?? _convs)),
      if (hub != null) conversationHubProvider.overrideWithValue(hub),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: AppShortcuts(
          sectionCount: 5,
          onGoSection: (_) {},
          child: const ConversationsPage(isWarehouse: true),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('شريطُ أوامرٍ وقائمةٌ ونائبٌ قبل الاختيار', (tester) async {
    await _pump(tester);

    expect(find.byType(AppCommandBar), findsOneWidget);
    expect(find.byType(InnerTopBar), findsNothing);
    expect(find.text('صيدلية النور'), findsOneWidget);
    expect(find.text('اختر محادثةً لقراءتها'), findsOneWidget);
  });

  testWidgets('النقرُ يفتح المحادثة والقائمةُ باقية', (tester) async {
    await _pump(tester);

    await tester.tap(find.text('صيدلية النور'));
    await tester.pumpAndSettle();

    // النائبُ رحل، والقائمةُ لم ترحل — وهذا جوهرُ التقسيم.
    expect(find.text('اختر محادثةً لقراءتها'), findsNothing);
    expect(find.text('صيدلية الشام'), findsOneWidget);
    expect(find.text('صيدلية اليرموك'), findsOneWidget);
  });

  testWidgets('الانتقالُ بين محادثتين بلا رجوع', (tester) async {
    await _pump(tester);

    await tester.tap(find.text('صيدلية النور'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('صيدلية اليرموك'));
    await tester.pumpAndSettle();

    // الثلاثةُ ما زالت في القائمة بعد تبديلين.
    for (final n in ['صيدلية النور', 'صيدلية الشام', 'صيدلية اليرموك']) {
      expect(find.text(n), findsWidgets, reason: n);
    }
  });

  testWidgets('عند ٩٠٠ ينقسم أيضاً — العتبةُ من حدَّي اللوحين', (tester) async {
    // ٣٠٠ للقائمة + ٤٦٠ للمحادثة + فسحة = ٨٢٠. وما فوقها يتّسع للوحين،
    // فلا معنى لإبقائه لوحاً واحداً.
    await _pump(tester, size: const Size(900, 800));

    expect(find.text('اختر محادثةً لقراءتها'), findsOneWidget);
    expect(find.text('صيدلية النور'), findsOneWidget);
  });

  testWidgets('ضيّقاً حقّاً: لا لوحَ محادثة', (tester) async {
    await _pump(tester, size: const Size(700, 800));

    expect(find.text('اختر محادثةً لقراءتها'), findsNothing);
    expect(find.text('صيدلية النور'), findsOneWidget);
  });

  // ── شارةُ غير المقروء أثناء القراءة ───────────────────────────────

  /// رقمُ شارة محادثةٍ بعينها، أو `null` إن لم تكن لها شارة.
  String? unreadBadge(WidgetTester tester, String name) {
    final tile = find.ancestor(
      of: find.text(name),
      matching: find.byType(ListTile),
    );
    final texts = tester
        .widgetList<Text>(find.descendant(of: tile, matching: find.byType(Text)))
        .map((t) => t.data)
        .toList();
    // الشارةُ رقمٌ مجرّد — والاسمُ والمعاينةُ والوقتُ ليست كذلك.
    return texts.firstWhere(
      (t) => t != null && RegExp(r'^\d+$|^99\+$').hasMatch(t),
      orElse: () => null,
    );
  }

  testWidgets('المحادثةُ المفتوحة لا تجمع شاراتٍ وأنت تقرؤها',
      (tester) async {
    final hub = _FakeHub();
    addTearDown(hub.dispose);
    await _pump(tester, hub: hub);

    // قبل الفتح: شارةٌ باثنين.
    expect(unreadBadge(tester, 'صيدلية النور'), '2');

    await tester.tap(find.text('صيدلية النور'));
    await tester.pumpAndSettle();
    expect(unreadBadge(tester, 'صيدلية النور'), isNull,
        reason: 'الفتحُ يُصفّرها');

    // تصل رسالةٌ وهو يقرأ — وهذا موضعُ العطب.
    hub.deliver('c1', 'رسالةٌ وأنت تقرأ');
    await tester.pumpAndSettle();

    expect(unreadBadge(tester, 'صيدلية النور'), isNull,
        reason: 'ما يُقرأ أمامك ليس «غير مقروء»');
  });

  testWidgets('محادثةٌ أخرى تجمع شارتَها كما ينبغي', (tester) async {
    final hub = _FakeHub();
    addTearDown(hub.dispose);
    await _pump(tester, hub: hub);

    await tester.tap(find.text('صيدلية النور'));
    await tester.pumpAndSettle();

    // الإصلاحُ يخصّ المفتوحةَ وحدها — ولا يُسكت البقية.
    hub.deliver('c2', 'رسالةٌ إلى غيرها');
    await tester.pumpAndSettle();

    expect(unreadBadge(tester, 'صيدلية الشام'), '1');
  });

  testWidgets('إغلاقُ اللوح يُعيد احتسابَ الوارد', (tester) async {
    final hub = _FakeHub();
    addTearDown(hub.dispose);
    await _pump(tester, hub: hub);

    await tester.tap(find.text('صيدلية النور'));
    await tester.pumpAndSettle();

    // Esc يُغلق اللوح — اصطلاحُ الشاشة.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    hub.deliver('c1', 'بعد الإغلاق');
    await tester.pumpAndSettle();

    expect(unreadBadge(tester, 'صيدلية النور'), '1',
        reason: 'لم يعد يقرؤها، فتُحتسب');
  });

  testWidgets('المُرسَلةُ تحمل علامةَ وصولٍ مفسَّرة', (tester) async {
    // كانت العلامةُ بأربعين بالمئة من الشفافية على فقاعةٍ داكنة،
    // فيظنّ المرسِلُ أن رسالته لم تصل وهي واصلة.
    await _pump(tester);

    await tester.tap(find.text('صيدلية النور'));
    await tester.pumpAndSettle();

    expect(find.text('متى تُجهَّز الطلبية؟'), findsOneWidget);

    // والعلامةُ تقول معناها بالإحامة — لا تبقى زخرفةً تُخمَّن.
    expect(
      find.byWidgetPredicate(
          (w) => w is Tooltip && w.message == 'وصلت إلى الخادم'),
      findsOneWidget,
    );
  });
}
