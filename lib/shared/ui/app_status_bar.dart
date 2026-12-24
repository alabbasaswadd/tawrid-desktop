import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:tawrid_app/app/theme/app_spacing.dart';
import 'package:tawrid_app/app/theme/app_tokens_ext.dart';
import 'package:tawrid_app/core/network/connectivity_state.dart';

/// إصدارُ التطبيق كما يظهر للمستخدم — يُطابق `version` في `pubspec.yaml`.
///
/// ثابتٌ مكتوب لا قراءةٌ من الحزمة: `package_info_plus` غيرُ معلَنٍ في
/// تبعيّات المشروع، والاعتمادُ على تبعيّةٍ عابرة يكسر البناء متى أسقطها
/// صاحبُها. يُحدَّث مع رفع الإصدار.
const String kAppVersion = '1.0.0';

/// ما يعرضه شريط الحالة عن الشاشة الحالية.
///
/// الشاشةُ تنشر، والشريطُ يعرض — فلا يعرف الشريطُ شيئاً عن الطلبات ولا
/// عن الأصناف، ولا تعرف الشاشةُ أين يُرسَم ما نشرته.
@immutable
class AppStatusInfo {
  const AppStatusInfo({
    this.countLabel,
    this.lastSync,
    this.busyLabel,
    this.progress,
  });

  /// عدّادُ ما تعرضه الشاشة: «١٢٨ صنفاً» · «٣ طلبات جديدة».
  final String? countLabel;

  /// متى جُلبت البيانات آخرَ مرّة.
  final DateTime? lastSync;

  /// عمليةٌ طويلة جارية — استيرادٌ أو تصدير.
  final String? busyLabel;

  /// تقدّمُها من صفرٍ إلى واحد، أو null لتقدّمٍ مجهول المدى.
  final double? progress;

  bool get isBusy => busyLabel != null;

  AppStatusInfo copyWith({
    String? countLabel,
    DateTime? lastSync,
    String? busyLabel,
    double? progress,
  }) =>
      AppStatusInfo(
        countLabel: countLabel ?? this.countLabel,
        lastSync: lastSync ?? this.lastSync,
        busyLabel: busyLabel ?? this.busyLabel,
        progress: progress ?? this.progress,
      );
}

/// تنشر فيه الشاشاتُ حالتَها ليقرأها شريط الحالة.
class AppStatusController extends Notifier<AppStatusInfo> {
  @override
  AppStatusInfo build() => const AppStatusInfo();

  /// تُنادى بعد كل جلبٍ ناجح — تضبط العدّاد ووقت المزامنة معاً.
  void synced({String? countLabel, DateTime? at}) {
    state = AppStatusInfo(
      countLabel: countLabel ?? state.countLabel,
      lastSync: at ?? DateTime.now(),
      busyLabel: state.busyLabel,
      progress: state.progress,
    );
  }

  void setCount(String? label) => state = AppStatusInfo(
        countLabel: label,
        lastSync: state.lastSync,
        busyLabel: state.busyLabel,
        progress: state.progress,
      );

  /// عمليةٌ طويلة بدأت أو تقدّمت. `progress` null = مدًى مجهول.
  void busy(String label, {double? progress}) => state = AppStatusInfo(
        countLabel: state.countLabel,
        lastSync: state.lastSync,
        busyLabel: label,
        progress: progress,
      );

  void idle() => state = AppStatusInfo(
        countLabel: state.countLabel,
        lastSync: state.lastSync,
      );

  /// تُفرَغ عند مغادرة الشاشة فلا يبقى عدّادُ شاشةٍ تحت شاشةٍ أخرى.
  void clear() => state = const AppStatusInfo();
}

final appStatusProvider =
    NotifierProvider<AppStatusController, AppStatusInfo>(
  AppStatusController.new,
);

/// شريطُ الحالة أسفل النافذة.
///
/// أقوى إشارةٍ بصرية مفردة على أن هذا برنامجُ سطح مكتب لا تطبيقُ هاتف:
/// سطرٌ رفيع دائمُ الحضور يقول حالَ الاتصال، وآخرَ مزامنة، وكم عنصراً
/// يُعرَض، وما يجري الآن — بلا أن يُزاحم المحتوى.
class AppStatusBar extends ConsumerWidget {
  const AppStatusBar({this.trailing, super.key});

  /// يُعرَض في نهاية القراءة قبل رقم الإصدار.
  final Widget? trailing;

  static const double height = 26;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = context.colors;
    final tk = context.tokens;
    final info = ref.watch(appStatusProvider);
    final style = context.text.labelSmall?.copyWith(color: tk.hint);

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: tk.surfaceAlt,
        border: Border(top: BorderSide(color: cs.outline)),
      ),
      child: Stack(
        children: [
          // شريطُ التقدّم خيطٌ على حافّة الشريط لا نافذةٌ تُحجب: الاستيراد
          // يطول، ومنعُ العمل طوالَه عقوبة.
          if (info.isBusy)
            PositionedDirectional(
              start: 0,
              end: 0,
              top: 0,
              child: LinearProgressIndicator(
                value: info.progress,
                minHeight: 2,
                backgroundColor: Colors.transparent,
                color: cs.primary,
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Row(
              children: [
                const _ConnectionDot(),
                const SizedBox(width: AppSpacing.md),

                if (info.isBusy) ...[
                  Flexible(
                    child: Text(
                      info.progress == null
                          ? info.busyLabel!
                          : '${info.busyLabel!} — ${(info.progress! * 100).round()}٪',
                      style: style?.copyWith(color: cs.primary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                ],

                if (info.lastSync != null) ...[
                  Text('آخر تحديث ${_clock(info.lastSync!)}', style: style),
                  const SizedBox(width: AppSpacing.md),
                ],

                if (info.countLabel != null)
                  Flexible(
                    child: Text(
                      info.countLabel!,
                      style: style,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),

                const Spacer(),
                if (trailing != null) ...[
                  trailing!,
                  const SizedBox(width: AppSpacing.md),
                ],
                Text('توريد $kAppVersion', style: style),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// ساعةُ الجدار بأربعة أرقام — لا «منذ دقيقتين»: الشريط يُقرأ بالعين
  /// الطرفية، والزمنُ النسبي يحتاج حساباً.
  static String _clock(DateTime t) {
    final l = t.toLocal();
    final h = l.hour.toString().padLeft(2, '0');
    final m = l.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}

/// نقطةُ الاتصال — خضراء متّصلاً، حمراء منقطعاً.
class _ConnectionDot extends StatelessWidget {
  const _ConnectionDot();

  @override
  Widget build(BuildContext context) {
    final tk = context.tokens;
    return ValueListenableBuilder<bool>(
      valueListenable: ServerReachability.unreachable,
      builder: (context, offline, _) {
        final color = offline ? tk.danger : tk.success;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              offline ? 'لا اتصال' : 'متّصل',
              style: context.text.labelSmall?.copyWith(color: color),
            ),
          ],
        );
      },
    );
  }
}
