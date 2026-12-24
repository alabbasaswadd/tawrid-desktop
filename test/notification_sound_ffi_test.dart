// الارتباطُ بـ`MessageBeep` — يُختبَر أنه يُحَلّ فعلاً.
//
// الدالّةُ تبتلع فشلَ الفتح عمداً (لا نغمةَ خيرٌ من سقوطِ البرنامج)،
// فاستدعاؤها بلا رميٍ لا يُثبت شيئاً: قد تكون صامتةً لأن الرمزَ لم
// يُوجَد. فيُبحَث عن الرمز هنا صراحةً.
@TestOn('windows')
library;

import 'dart:ffi';

import 'package:flutter_test/flutter_test.dart';
import 'package:tawrid_app/core/platform/notification_sound.dart';

typedef _MessageBeepNative = Int32 Function(Uint32 uType);
typedef _MessageBeepDart = int Function(int uType);

void main() {
  test('رمزُ MessageBeep موجودٌ في user32', () {
    final user32 = DynamicLibrary.open('user32.dll');
    final beep = user32
        .lookupFunction<_MessageBeepNative, _MessageBeepDart>('MessageBeep');
    expect(beep, isNotNull);
  });

  test('التشغيلُ لا يرمي', () {
    expect(playNotificationTone, returnsNormally);
    // ومرّةً ثانية: المكتبةُ تُفتَح مرّةً وتُخزَّن.
    expect(playNotificationTone, returnsNormally);
  });
}
