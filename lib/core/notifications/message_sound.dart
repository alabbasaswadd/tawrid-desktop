import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:tawrid_app/core/platform/notification_sound.dart';
import 'package:tawrid_app/core/realtime/conversation_hub.dart';

const _kMessageSoundKey = 'message_sound_enabled';

/// هل تُسمَع نغمةٌ عند وصول رسالة؟
///
/// مُفعَّلةٌ افتراضياً: البرنامج يُفتَح على شاشةٍ أخرى أكثرَ ممّا يُفتَح
/// على المحادثات، والرسالةُ التي لا يُنبَّه إليها تنتظر ساعةً.
class MessageSoundController extends Notifier<bool> {
  @override
  bool build() {
    _load();
    return true;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final v = prefs.getBool(_kMessageSoundKey);
    if (v != null) state = v;
  }

  Future<void> set(bool enabled) async {
    state = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kMessageSoundKey, enabled);
  }
}

final messageSoundProvider =
    NotifierProvider<MessageSoundController, bool>(MessageSoundController.new);

/// مُشغّلُ النغمة — مُعرَّفٌ مزوّداً ليُستبدَل في الاختبار.
typedef TonePlayer = void Function();

final tonePlayerProvider = Provider<TonePlayer>((ref) => playNotificationTone);

/// يستمع للقناة ويُنغّم عند كلِّ رسالةٍ واردة.
///
/// موضعُه الهيكلُ لا شاشةُ المحادثات: الرسالةُ تصل وأنت في الطلبات أو
/// في أدويتك، وهناك تحديداً تنفع النغمة. ولو كان في شاشة المحادثات
/// لما سُمع إلا وأنت تنظر إليها أصلاً.
///
/// ورسالتي أنا تعود عبر القناة لتظهر على بقيّة أجهزتي — ولا يُنغَّم لها.
final messageSoundListenerProvider = Provider<void>((ref) {
  final sub = ref.watch(conversationHubProvider).messages.listen((event) {
    if (event.message.isFromMe) return;
    if (!ref.read(messageSoundProvider)) return;
    ref.read(tonePlayerProvider)();
  });
  ref.onDispose(sub.cancel);
});
