import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tawrid_app/app/router/routes.dart';
import 'package:tawrid_app/app/theme/app_spacing.dart';
import 'package:tawrid_app/app/theme/app_tokens_ext.dart';
import 'package:tawrid_app/core/network/api_exception.dart';
import 'package:tawrid_app/core/realtime/conversation_hub.dart';
import 'package:tawrid_app/models/conversation_models.dart';
import 'package:tawrid_app/repositories/conversation_repository.dart';
import 'package:tawrid_app/shared/ui/ui.dart';
import 'package:tawrid_app/shared/utils/relative_time.dart';
import 'package:tawrid_app/shared/widgets/app_states.dart';
import 'package:tawrid_app/features/conversations/conversation_chat_page.dart';

class ConversationsPage extends ConsumerStatefulWidget {
  const ConversationsPage({required this.isWarehouse, super.key});

  final bool isWarehouse;

  @override
  ConsumerState<ConversationsPage> createState() => _ConversationsPageState();
}

class _ConversationsPageState extends ConsumerState<ConversationsPage> {
  List<Conversation> _conversations = const [];
  bool _loading = true;

  /// المحادثةُ المعروضة في اللوح المجاور — معرّفُها لا نسختُها.
  String? _openId;

  /// المحادثةُ التي يقرأها الآن — في اللوح المجاور أو مدفوعةً فوق الشاشة.
  ///
  /// غيرُ [_openId]: ذاك يقرّر ما يُرسَم في اللوح المجاور وحده، وهذا
  /// يقرّر هل تُحتسب الرسالةُ الواردة غيرَ مقروءة. وهما يفترقان حين
  /// تُدفَع المحادثةُ فوق الشاشة في نافذةٍ ضيّقة: لا لوحَ يُرسَم، وهو
  /// يقرأ مع ذلك.
  String? _readingId;
  ApiException? _error;

  StreamSubscription<IncomingMessage>? _liveSub;

  ConversationRepository get _repo => widget.isWarehouse
      ? ref.read(whConversationRepositoryProvider)
      : ref.read(phConversationRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _load();

    // القائمة تُعدَّل محلياً لا تُعاد من الشبكة: إعادة الجلب كانت تُطلِق
    // GET /conversations عند كل رسالة — ومنها رسالتي أنا العائدة عبر
    // القناة. طلبٌ كامل لتغيير ثلاثة حقول نعرفها من الحدث نفسه.
    _liveSub = ref
        .read(conversationHubProvider)
        .messages
        .listen(_applyIncoming);
  }

  @override
  void dispose() {
    _liveSub?.cancel();
    super.dispose();
  }

  /// يُحدّث الكاش من الرسالة نفسها — بلا شبكة.
  ///
  /// الحدث يحمل كل ما يتغيّر: نصّ المعاينة، ووقت آخر نشاط، وعدّاد غير
  /// المقروء. والمحادثة تقفز إلى الأعلى لأن الترتيب بآخر نشاط.
  void _applyIncoming(IncomingMessage event) {
    if (!mounted) return;

    final index = _conversations.indexWhere(
      (c) => c.id == event.conversationId,
    );

    // محادثة لا نعرفها — بدأها الطرف الآخر للتوّ. هنا وحدها نسأل الشبكة،
    // فبياناتها (الاسم والجهة) ليست في الحدث.
    if (index == -1) {
      _load();
      return;
    }

    // رسالةٌ تصل إلى محادثةٍ مفتوحةٍ أمامه ليست «غير مقروءة».
    //
    // كانت تُحتسب: فيبقى الصفُّ يحمل رقماً وصاحبُه يقرأ الرسالةَ وهي
    // تُكتب أمامه. والعدّادُ العامّ كان يُصيب — شاشةُ المحادثة تُنقصه
    // بواحدٍ لكلِّ واردة — فيختلف الصفُّ عن مجموعه.
    //
    // وأسوأُ منه ما يلي: الرقمُ العالقُ في الصفّ يُنقِص العدّادَ العامّ
    // مرّةً ثانية حين تُفتَح المحادثةُ ثانيةً، فيهبط العامُّ دون حقيقته
    // وتختفي شارةُ محادثاتٍ أخرى لم تُقرأ.
    final reading = event.conversationId == _readingId;

    final old = _conversations[index];
    final updated = old.copyWith(
      lastMessageText: event.message.content,
      updatedAt: event.message.createdAt,
      // رسالتي أنا لا تزيد عدّاد غير المقروء عندي.
      unreadCount: (event.message.isFromMe || reading)
          ? old.unreadCount
          : old.unreadCount + 1,
    );

    setState(() {
      _conversations = [
        updated,
        ...[..._conversations]..removeAt(index),
      ];
    });
  }

  /// يصفّر عدّاد محادثة فُتحت — الشاشة تُعلّمها مقروءة في الخادم.
  void _clearUnread(String conversationId) {
    final index = _conversations.indexWhere((c) => c.id == conversationId);
    if (index == -1 || _conversations[index].unreadCount == 0) return;

    // العدّاد العام في الصدفة يُنقَص بالقدر نفسه — محلياً لا بسؤال الخادم.
    reduceUnreadConversations(
      ref,
      isWarehouse: widget.isWarehouse,
      readCount: _conversations[index].unreadCount,
    );

    setState(() {
      _conversations = [..._conversations]
        ..[index] = _conversations[index].copyWith(unreadCount: 0);
    });
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final convs = await _repo.getConversations();
      if (!mounted) return;
      setState(() {
        _conversations = convs;
        _loading = false;
      });
      invalidateUnreadConversations(ref, isWarehouse: widget.isWarehouse);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = ApiException.from(e);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppCommandBar(
        crumbs: const [Crumb('المحادثات')],
        showRefresh: true,
        onRefresh: _loading ? null : _load,
      ),
      body: AppScreenIntents(
        onRefresh: _loading ? null : _load,
        onDismiss:
            _openId == null
                ? null
                : () => setState(() {
                      _openId = null;
                      _readingId = null;
                    }),
        child: _buildBody(),
      ),
    );
  }

  /// حدّا لوحَي المحادثات — مُعرَّفان مرّةً ليتطابق القرارُ والرسم.
  static const _minList = 300.0;
  static const _minChat = 460.0;

  /// يفتح المحادثة: في اللوح المجاور إن كان قائماً، وبالدفع إن لم يكن.
  void _open(Conversation conv, {required bool split}) {
    // الصفر فوراً لا بعد العودة: الشاشة تُعلّمها مقروءة في الخادم،
    // وإبقاء الشارة حتى الرجوع يُقرأ تأخّراً.
    _clearUnread(conv.id);

    if (split) {
      setState(() {
        _openId = conv.id;
        _readingId = conv.id;
      });
      return;
    }

    // مدفوعةً: لا لوحَ يُرسَم فلا يُضبَط [_openId]، لكنه يقرأ — ويُمسَح
    // عند عودته فيعود الوارِدُ إليها غيرَ مقروء.
    setState(() => _readingId = conv.id);
    unawaited(_pushChat(conv));
  }

  Future<void> _pushChat(Conversation conv) async {
    await context.push(
      widget.isWarehouse
          ? TRoutes.whConversationDetail(
              conv.id,
              conv.otherPartyName,
              partyId: conv.otherPartyId,
              partyType: conv.otherPartyType,
            )
          : TRoutes.phConversationDetail(
              conv.id,
              conv.otherPartyName,
              partyId: conv.otherPartyId,
              partyType: conv.otherPartyType,
            ),
    );
    if (mounted) setState(() => _readingId = null);
  }

  Widget _buildBody() {
    if (_loading) {
      return const AppListSkeleton(variant: SkeletonVariant.row, count: 7);
    }
    if (_error != null) return ErrorState.of(_error!, onRetry: _load);
    if (_conversations.isEmpty) {
      return const EmptyState(
        message: 'لا توجد محادثات بعد',
        icon: Icons.chat_bubble_outline,
      );
    }

    final open =
        _conversations.where((c) => c.id == _openId).firstOrNull;

    return LayoutBuilder(builder: (context, box) {
      // نفسُ السؤال ونفسُ الجواب: ما يُقرّر الرسمَ يُقرّر فعلَ النقر.
      final split = AppSplitView.splitsAt(
        box.maxWidth,
        minMasterWidth: _minList,
        minDetailWidth: _minChat,
      );

      final list = ListView.separated(
        itemCount: _conversations.length,
        separatorBuilder: (_, _) => const Divider(height: 1, indent: 76),
        itemBuilder: (_, i) {
          final conv = _conversations[i];
          return _ConversationTile(
            conversation: conv,
            selected: conv.id == _openId,
            onTap: () => _open(conv, split: split),
          );
        },
      );

    // تقسيمٌ دائم — اصطلاحُ كل عميل مراسلةٍ مكتبي: القائمةُ تبقى،
    // والمحادثةُ تُرسَم بجانبها. وكان فتحُ محادثةٍ يُخفي القائمة كلّها،
    // فالانتقالُ من محادثةٍ إلى أخرى رجوعٌ ثم دخول.
      return AppSplitView(
      storageKey: 'conversations',
      initialMasterFraction: 0.34,
      minMasterWidth: _minList,
      minDetailWidth: _minChat,
      master: list,
      detail: open == null
          ? null
          : ConversationChatPage(
              // المفتاحُ يُعيد بناء اللوح عند تبديل المحادثة — بدونه
              // تبقى رسائلُ السابقة معروضةً تحت اسم اللاحقة.
              key: ValueKey(open.id),
              conversationId: open.id,
              title: open.otherPartyName,
              isWarehouse: widget.isWarehouse,
              otherPartyId: open.otherPartyId,
              otherPartyType: open.otherPartyType,
              embedded: true,
            ),
      placeholder: const AppSplitPlaceholder(
        message: 'اختر محادثةً لقراءتها',
        icon: AppIcons.messageSquare,
      ),
      );
    });
  }
}

// ── صف المحادثة ──────────────────────────────────────────────────────────
class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    required this.conversation,
    required this.onTap,
    this.selected = false,
  });

  final Conversation conversation;
  final VoidCallback onTap;

  /// المعروضةُ في اللوح المجاور — تُميَّز فيُعرف أيُّ محادثةٍ تُقرأ.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final tk = context.tokens;

    final isWh = conversation.otherPartyType == 'warehouse';
    final avatarColor = isWh ? cs.primary : cs.secondary;
    final initial = conversation.otherPartyName.isNotEmpty
        ? conversation.otherPartyName[0]
        : '؟';
    final hasUnread = conversation.unreadCount > 0;

    return ListTile(
      // المحادثةُ المعروضة تُميَّز بسطحها: بلا ذلك لا يُعرف أيُّ صفٍّ
      // يقابل ما في اللوح المجاور.
      selected: selected,
      selectedTileColor: context.tokens.brandSurface,
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.page,
        vertical: AppSpacing.xs,
      ),
      leading: Stack(
        clipBehavior: Clip.none,
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: avatarColor.withValues(alpha: 0.14),
            child: Text(
              initial,
              style: context.text.titleMedium?.copyWith(color: avatarColor),
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            child: Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: avatarColor,
                shape: BoxShape.circle,
                border: Border.all(color: cs.surface, width: 2),
              ),
              child: Icon(
                isWh ? Icons.warehouse_outlined : Icons.local_pharmacy_outlined,
                size: 8,
                color: cs.onPrimary,
              ),
            ),
          ),
        ],
      ),
      title: Text(
        conversation.otherPartyName,
        style: context.text.titleSmall?.copyWith(
          fontWeight: hasUnread ? FontWeight.w700 : FontWeight.w500,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: conversation.lastMessageText != null
          ? Text(
              conversation.lastMessageText!,
              style: context.text.bodySmall?.copyWith(
                color: hasUnread ? cs.onSurface : tk.hint,
                fontWeight: hasUnread ? FontWeight.w500 : null,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            )
          : null,
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            formatSmartTimestamp(conversation.updatedAt),
            style: context.text.labelSmall?.copyWith(
              color: hasUnread ? cs.primary : tk.hint,
            ),
          ),
          if (hasUnread) ...[
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: cs.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              constraints: const BoxConstraints(minWidth: 20),
              child: Text(
                conversation.unreadCount > 99
                    ? '99+'
                    : '${conversation.unreadCount}',
                style: context.text.labelSmall?.copyWith(
                  color: cs.onPrimary,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
