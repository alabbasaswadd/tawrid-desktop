import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tawrid_app/app/theme/app_spacing.dart';
import 'package:tawrid_app/app/theme/app_tokens_ext.dart';
import 'package:tawrid_app/core/network/api_exception.dart';
import 'package:tawrid_app/core/notifications/message_sound.dart';
import 'package:tawrid_app/models/notification_models.dart';
import 'package:tawrid_app/repositories/notification_repository.dart';
import 'package:tawrid_app/shared/ui/ui.dart';
import 'package:tawrid_app/shared/widgets/app_states.dart';

// إعدادات الإشعارات — القائمة كلها تأتي من كتالوج الخادم (النوع والعنوان
// والوصف وهل هو قابل للتعطيل)، فالتطبيق لا يعرف الأنواع مسبقاً ونوع جديد
// في الخادم يظهر هنا بلا تحديث للتطبيق.
class NotificationSettingsPage extends ConsumerStatefulWidget {
  const NotificationSettingsPage({required this.isWarehouse, super.key});

  final bool isWarehouse;

  @override
  ConsumerState<NotificationSettingsPage> createState() =>
      _NotificationSettingsPageState();
}

class _NotificationSettingsPageState
    extends ConsumerState<NotificationSettingsPage> {
  List<NotificationSetting>? _settings;
  bool _loading = true;
  ApiException? _error;
  final Set<int> _saving = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list =
          await notificationRepositoryOf(ref, widget.isWarehouse).getSettings();
      if (!mounted) return;
      setState(() {
        _settings = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = ApiException.from(e);
        _loading = false;
      });
    }
  }

  // الخادم يدمج التغييرات ولا يستبدل القائمة، فإرسال مفتاح واحد آمن،
  // ويُرجع القائمة كاملةً بعد التعديل فنعرض حالته النهائية بلا طلب ثانٍ.
  Future<void> _toggle(NotificationSetting s, bool value) async {
    setState(() => _saving.add(s.typeCode));
    try {
      final updated = await notificationRepositoryOf(ref, widget.isWarehouse)
          .updateSettings({s.typeCode: value});
      if (!mounted) return;
      setState(() => _settings = updated);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, ApiException.from(e).message);
    } finally {
      if (mounted) setState(() => _saving.remove(s.typeCode));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppCommandBar(
        crumbs: [
          // تُدفَع من «حسابي»، فلها محطّةٌ تعود إليها.
          Crumb('حسابي', onTap: () => Navigator.of(context).maybePop()),
          const Crumb('إعدادات الإشعارات'),
        ],
        showRefresh: true,
        onRefresh: _loading ? null : _load,
      ),
      // السحبُ للتحديث رحل: لا إبهامَ يسحب شاشةَ مكتب. وحلّ محلَّه
      // زرٌّ في الشريط و‍F5.
      body: AppScreenIntents(
        onRefresh: _loading ? null : _load,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const AppDetailSkeleton();
    if (_error != null) return ErrorState.of(_error!, onRetry: _load);

    // خلوُّ كتالوج الخادم لا يُخفي ما لا يأتي منه.
    //
    // كانت الشاشةُ ترجع بحالةِ فراغٍ قبل أن تبني شيئاً، فيختفي معها
    // مفتاحُ النغمة — وهو إعدادٌ محلّيٌّ لا شأنَ للخادم به. فيُبنى
    // الجسمُ كاملاً، وتُوضَع حالةُ الفراغ في موضع القائمة وحدها.
    final settings = _settings ?? const <NotificationSetting>[];

    final tk = context.tokens;

    return BoardContent(
      child: ListView(
      padding: EdgeInsets.fromLTRB(context.pageGutter, AppSpacing.md,
          context.pageGutter, AppSpacing.x3l),
      children: [
        Text(
          'هذه المفاتيح تتحكّم بالتنبيه الفوري فقط — كل إشعار يُحفظ في الصندوق '
          'مهما كانت حالة مفتاحه.',
          style: context.text.bodySmall?.copyWith(color: tk.hint),
        ),
        const SizedBox(height: AppSpacing.md),

        // ── التنبيه الصوتي ───────────────────────────────────────────
        // محلُّه هنا لا في «حسابي»: هو تفضيلُ إشعارٍ كبقيّة ما في هذه
        // الشاشة. والفرقُ أنه محلّيٌّ لهذا الجهاز — لا يسافر مع الحساب
        // إلى جهازٍ آخر، فيقوله سطرُه.
        AppCard(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('نغمة عند وصول رسالة',
                        style: context.text.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      'نغمةُ تنبيه ويندوز القصيرة، تُسمَع في أيّ شاشةٍ كنت. '
                      'ومستواها من إعدادات صوت النظام.',
                      style:
                          context.text.bodySmall?.copyWith(color: tk.hint),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Icon(Icons.computer_outlined, size: 13, color: tk.hint),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'إعدادُ هذا الجهاز وحده',
                            style: context.text.labelSmall
                                ?.copyWith(color: tk.hint),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Switch(
                value: ref.watch(messageSoundProvider),
                onChanged: (v) =>
                    ref.read(messageSoundProvider.notifier).set(v),
              ),
            ],
          ),
        ),

        const SizedBox(height: AppSpacing.lg),

        // بطاقتان في السطر متى اتّسع: المفاتيحُ قصيرةٌ، وعمودٌ واحدٌ
        // منها على شاشةٍ عريضة خيطٌ وسط فراغ.
        if (settings.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.x2l),
            child: EmptyState(
              icon: Icons.tune,
              message: 'لا أنواع إشعارات متاحة لهذا الحساب',
            ),
          )
        else
        LayoutBuilder(
          builder: (context, box) {
            final two = box.maxWidth >= 720;
            final width =
                two ? (box.maxWidth - AppSpacing.md) / 2 : box.maxWidth;
            return Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.md,
              children: [
        for (final s in settings)
          SizedBox(
            width: width,
            child: AppCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.label.isEmpty ? s.code : s.label,
                            style: context.text.titleSmall),
                        if (s.description.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(s.description,
                              style:
                                  context.text.bodySmall?.copyWith(color: tk.hint)),
                        ],
                        if (!s.configurable) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Row(
                            children: [
                              Icon(Icons.lock_outline, size: 13, color: tk.hint),
                              const SizedBox(width: 4),
                              // يتقلّص بما بقي: البطاقةُ صارت نصفَ عرضٍ
                              // في شبكةٍ من عمودين، وسطرٌ لا يتقلّص
                              // يفيض بما نقص.
                              Flexible(
                                child: Text(
                                  'إشعار نظام — لا يمكن تعطيله',
                                  style: context.text.labelSmall
                                      ?.copyWith(color: tk.hint),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  if (_saving.contains(s.typeCode))
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    Switch(
                      value: s.pushEnabled,
                      onChanged:
                          s.configurable ? (v) => _toggle(s, v) : null,
                    ),
                ],
              ),
            ),
          ),
              ],
            );
          },
        ),
      ],
      ),
    );
  }
}
