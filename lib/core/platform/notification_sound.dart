import 'dart:ffi';
import 'dart:io';

/// نغمةُ وصول رسالة.
///
/// صوتُ النظام نفسه لا ملفٌّ نحمله: الصوتُ المرفق يحتاج حزمةَ تشغيل
/// وأصلاً في `assets` وإذناً، ويخرج بحجمٍ وعِلّة؛ وويندوز يحمل نغمةَ
/// تنبيهٍ قصيرة يعرفها المستخدم ويضبط مستواها من إعداداته. ونحن نريد
/// «نغمةً بسيطة» لا هويّةً صوتية.
///
/// وهو كذلك أصدق: من أسكت أصواتَ نظامه لا يُفاجأ بصوتٍ منّا.
typedef _MessageBeepNative = Int32 Function(Uint32 uType);
typedef _MessageBeepDart = int Function(int uType);

/// `MB_ICONASTERISK` — نغمةُ «معلومة» القصيرة، لا نغمةُ الخطأ.
const int _mbIconAsterisk = 0x00000040;

/// تُفتَح المكتبةُ مرّةً لا مع كلِّ رسالة.
_MessageBeepDart? _beep;
bool _resolved = false;

_MessageBeepDart? _resolve() {
  if (_resolved) return _beep;
  _resolved = true;
  try {
    _beep = DynamicLibrary.open('user32.dll')
        .lookupFunction<_MessageBeepNative, _MessageBeepDart>('MessageBeep');
  } catch (_) {
    // لا نغمةَ خيرٌ من سقوطِ البرنامج على مكتبةٍ لم تُفتَح.
    _beep = null;
  }
  return _beep;
}

/// يُشغّل نغمةَ التنبيه. يصمت بلا ضجّةٍ حيث لا يُتاح.
void playNotificationTone() {
  if (!Platform.isWindows) return;
  _resolve()?.call(_mbIconAsterisk);
}
