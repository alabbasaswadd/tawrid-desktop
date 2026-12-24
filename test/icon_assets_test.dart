// أيقوناتُ نظام التصميم — سلامةُ ملفّاتها.
//
// التصديرُ من Figma يُدرج أحياناً إطارَ اللوحة مع الأيقونة: مستطيلَ
// خلفيةٍ أبيض بمقاسِ الصفحة وحدّاً شفّافاً. و`AppIcon` يُلوّن كلَّ مسارٍ
// بـ`ColorFilter.srcIn`، فيُطلى ذلك المستطيلُ بلون الأيقونة ويُغطّي
// الرسمَ كلَّه — فتظهر الأيقونةُ **مربّعاً مصمتاً** لا رمزاً.
//
// حدث هذا فعلاً في `chevron_down` و`chevron_up` و`eye` و`log_out`،
// ولم يُكشف إلا بالنظر إلى التطبيق وهو يعمل: مؤشّراتُ فرز الجداول كانت
// مربّعاتٍ رماديّة. وهذا الاختبار يمنع عودتَه عند أيّ تصديرٍ جديد.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tawrid_app/shared/ui/app_icon.dart';

void main() {
  final dir = Directory('assets/icons');

  test('مجلّد الأيقونات موجود وفيه ملفّات', () {
    expect(dir.existsSync(), isTrue);
    expect(dir.listSync().whereType<File>(), isNotEmpty);
  });

  test('كل أيقونة في AppIcons لها ملفّ', () {
    for (final icon in AppIcons.values) {
      expect(File(icon.asset).existsSync(), isTrue,
          reason: 'ملفٌّ مفقود: ${icon.asset}');
    }
  });

  group('لا إطارَ لوحةٍ في أيّ أيقونة', () {
    for (final icon in AppIcons.values) {
      test(icon.name, () {
        final svg = File(icon.asset).readAsStringSync();

        // مستطيلُ خلفيةٍ مطليّ — يُطلى بلون الأيقونة فيُغطّيها.
        expect(svg.contains('fill="white"'), isFalse,
            reason: '${icon.asset}: مستطيلُ خلفيةٍ من إطار Figma');

        // حدُّ اللوحة الشفّاف — يصحبه المستطيل عادةً.
        expect(svg.contains('fill-opacity'), isFalse,
            reason: '${icon.asset}: حدُّ لوحةٍ من إطار Figma');

        // إحداثيّاتٌ سالبةٌ كبيرة = رسمٌ خارج صندوق العرض.
        expect(RegExp(r'[Mm]\s*-\d{3,}').hasMatch(svg), isFalse,
            reason: '${icon.asset}: مسارٌ خارج viewBox');

        // وفيها رسمٌ فعليّ.
        expect(
          svg.contains('<path') || svg.contains('<rect') ||
              svg.contains('<circle'),
          isTrue,
          reason: '${icon.asset}: بلا رسم',
        );
      });
    }
  });
}
