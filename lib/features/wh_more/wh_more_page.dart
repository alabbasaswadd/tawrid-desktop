import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tawrid_app/app/router/routes.dart';
import 'package:tawrid_app/app/theme/app_spacing.dart';
import 'package:tawrid_app/app/theme/app_tokens_ext.dart';
import 'package:tawrid_app/app/theme/font_scale_provider.dart';
import 'package:tawrid_app/core/session/warehouse_session.dart';
import 'package:tawrid_app/models/enums.dart';
import 'package:tawrid_app/models/warehouse_auth_models.dart';
import 'package:tawrid_app/repositories/warehouse_profile_repository.dart';
import 'package:tawrid_app/shared/ui/ui.dart';
import 'package:tawrid_app/shared/widgets/font_scale_sheet.dart';

// حساب المستودع — لوحةُ إعدادات، لا قائمةُ هاتف.
//
// ما تغيّر عن شكلها السابق:
//
// • قائمةُ الصفوف ذاتِ الشيفرونات صارت بطاقاتٍ في شبكة. الصفُّ
//   بشيفرونٍ اصطلاحُ هاتف: عمودٌ واحد يُمرَّر بالإبهام، وكلُّ بندٍ
//   عنوانٌ مجرّد لأن الشاشة لا تتّسع لأكثر. وعلى شاشةٍ عريضة يصير
//   ذلك عموداً نحيلاً وسط فراغٍ واسع، وستّةُ عناوينَ لا يقول أيُّها
//   ما يفعل.
//
// • كلُّ بندٍ صار يقول ما خلفه بسطر. «إعدادات الطلبيات» لا تُنبئ
//   بالحدّ الأدنى للطلب، و«إعلانات الخصم» لا تُنبئ بأنها ما تراه
//   الصيدليةُ في شريطها.
//
// • زرُّ الخروج الأحمرُ العريض رحل إلى شريط الأوامر. كان بعرض الشاشة
//   في أسفل القائمة — موضعُ الزرِّ الأهمّ في الهاتف، وهو هنا أخطرُ ما
//   فيها لا أهمُّه.
class WhMorePage extends ConsumerWidget {
  const WhMorePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(warehouseMeProvider).value;
    final isAdmin = me?.role == WarehouseUserRole.admin;

    return Scaffold(
      appBar: AppCommandBar(
        crumbs: const [Crumb('حسابي')],
        actions: [
          AppToolbarButton(
            label: 'الملف الشخصي',
            icon: AppIcons.user,
            primary: true,
            onPressed: () => context.push(TRoutes.whProfile),
          ),
          AppToolbarButton(
            label: 'تسجيل الخروج',
            icon: AppIcons.logOut,
            iconOnly: true,
            danger: true,
            tooltip: 'تسجيل الخروج من حساب المستودع',
            onPressed: () => _confirmLogout(context, ref),
          ),
        ],
      ),
      body: AppScreenIntents(
        child: BoardContent(
          child: LayoutBuilder(
            builder: (context, box) {
              // عمودان حين يتّسع: الهويّةُ بطاقةٌ واحدة قصيرة،
              // والإعداداتُ شبكةٌ تطول. ووضعُهما تحت بعضٍ يترك نصفَ
              // الشاشة فارغاً إلى جانب بطاقةٍ بارتفاع مئة بكسل.
              final wide = box.maxWidth >= 900;
              final identity = _identityColumn(context, me);
              final settings = _settingsColumn(context, ref, isAdmin: isAdmin);

              final content = wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 4, child: identity),
                        const SizedBox(width: AppSpacing.x2l),
                        // الإعداداتُ أوسع: هي الشبكةُ وهي ما يُتصفَّح.
                        Expanded(flex: 7, child: settings),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        identity,
                        const SizedBox(height: AppSpacing.xl),
                        settings,
                      ],
                    );

              return ListView(
                padding: EdgeInsets.fromLTRB(context.pageGutter, AppSpacing.md,
                    context.pageGutter, AppSpacing.x3l),
                children: [content],
              );
            },
          ),
        ),
      ),
    );
  }

  /// عمودُ الهويّة — من أنت وأين.
  Widget _identityColumn(BuildContext context, WarehouseMe? me) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppSectionHeader(
          title: 'المستودع',
          appIcon: AppIcons.warehouse,
          subtitle: 'بياناتُ حسابك كما تراها الصيدليات',
        ),
        const SizedBox(height: AppSpacing.sm),
        _IdentityCard(me: me),
        const SizedBox(height: AppSpacing.lg),
        AppCard(
          onTap: () => context.push(TRoutes.whProfile),
          child: Row(
            children: [
              AppIcon(AppIcons.user, size: 20, color: context.colors.primary),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('الملف الشخصي', style: context.text.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      'هاتفُك ومناطقُ تغطية مستودعك',
                      style: context.text.bodySmall
                          ?.copyWith(color: context.tokens.hint),
                    ),
                  ],
                ),
              ),
              AppIcon(AppIcons.chevronForwardRtl,
                  size: 16, color: context.tokens.hint),
            ],
          ),
        ),
      ],
    );
  }

  /// عمودُ الإعدادات — شبكةُ بطاقاتٍ تقول كلٌّ منها ما خلفها.
  Widget _settingsColumn(
    BuildContext context,
    WidgetRef ref, {
    required bool isAdmin,
  }) {
    final tiles = <_Setting>[
      _Setting(
        icon: AppIcons.bell,
        title: 'الإشعارات',
        description: 'ما يصلك منها وما يُسكَت عنه.',
        onTap: () => context.push(TRoutes.whNotificationSettings),
      ),
      _Setting(
        icon: AppIcons.fileText,
        title: 'حجم الخط',
        description: 'يُكبَّر الخطُّ في البرنامج كلِّه.',
        value: ref.watch(fontScaleProvider).label,
        onTap: () => showFontScaleSheet(context, ref),
      ),
      // الحدّ الأدنى إعدادُ بائعٍ يضبطه كلُّ مستودعٍ لنفسه — متاحٌ
      // للدورين كمناطق التغطية، لا للمدير وحده.
      _Setting(
        icon: AppIcons.clipboardList,
        title: 'إعدادات الطلبيات',
        description: 'أدنى مبلغٍ تقبله في الطلبية الواحدة.',
        onTap: () => context.push(TRoutes.whOrderSettings),
      ),
      // إدارةُ الموظّفين للمدير وحده — الخادمُ يفرضها بسياسة
      // Warehouse.Admin، فإظهارُها للموظّف إرسالٌ إلى 403.
      if (isAdmin)
        _Setting(
          icon: AppIcons.user,
          title: 'موظفو المستودع',
          description: 'من يدخل باسم مستودعك وبأيّ صلاحية.',
          onTap: () => context.push(TRoutes.whUsers),
        ),
      _Setting(
        icon: AppIcons.tag,
        title: 'إعلانات الخصم',
        description: 'ما تراه الصيدليةُ في شريط إعلاناتها.',
        onTap: () => context.push(TRoutes.whAnnouncements),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppSectionHeader(
          title: 'الإعدادات',
          appIcon: AppIcons.sliders,
        ),
        const SizedBox(height: AppSpacing.sm),
        LayoutBuilder(
          builder: (context, box) {
            // بطاقتان في السطر متى اتّسع، وواحدةٌ متى ضاق — والبلاطةُ
            // لا تقلّ عن مئتين وستّين فيسعها سطرُها ووصفُها.
            final two = box.maxWidth >= 560;
            final width = two
                ? (box.maxWidth - AppSpacing.md) / 2
                : box.maxWidth;

            return Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.md,
              children: [
                for (final t in tiles)
                  SizedBox(width: width, child: _SettingCard(setting: t)),
              ],
            );
          },
        ),
      ],
    );
  }

  void _confirmLogout(BuildContext context, WidgetRef ref) {
    () async {
      final ok = await AppDialog.confirm(
        context,
        title: 'تسجيل الخروج',
        message: 'هل تريد تسجيل الخروج من حساب المستودع؟',
        confirmLabel: 'خروج',
        danger: true,
      );
      if (!ok) return;
      await ref.read(warehouseSessionProvider.notifier).clear();
      if (context.mounted) AppToast.success(context, 'تم تسجيل الخروج');
    }();
  }
}

/// بطاقةُ الهويّة — الاسمُ والرمزُ والمكانُ والهاتف.
///
/// كانت سطرين: اسمٌ ثم «مدينة · هاتف». وعلى سطح المكتب متّسعٌ لجدولٍ
/// صغير يُقرأ بنظرة، فلا يُضطرّ المستودعُ إلى فتح ملفّه ليرى رمزه.
class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.me});

  final WarehouseMe? me;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final tk = context.tokens;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: tk.brandSurface,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child:
                      AppIcon(AppIcons.warehouse, size: 22, color: cs.primary),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      me?.warehouseName ?? 'مستودعي',
                      style: context.text.titleLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    // «موثّق» صادقةٌ بحكم الوصول: الحسابُ غيرُ المقبول
                    // يُحجب خلف شاشة حالة الحساب ولا يبلغ هذه الشاشة.
                    const StatusBadge(
                      label: 'موثّق',
                      tone: StatusTone.success,
                      icon: Icons.verified_outlined,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (me != null) ...[
            const SizedBox(height: AppSpacing.lg),
            _Field(label: 'رمز المستودع', value: me!.warehouseCode),
            Divider(height: AppSpacing.lg, color: cs.outline),
            _Field(
              label: 'المدير التقني',
              value: '${me!.firstName} ${me!.lastName}'.trim(),
            ),
            Divider(height: AppSpacing.lg, color: cs.outline),
            _Field(label: 'الهاتف', value: me!.phone),
            Divider(height: AppSpacing.lg, color: cs.outline),
            _Field(
              label: 'المكان',
              value: [me!.governorate, me!.city]
                  .where((s) => s.isNotEmpty)
                  .join(' — '),
            ),
          ],
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: context.text.bodySmall?.copyWith(color: context.tokens.hint),
          ),
        ),
        Expanded(
          child: Text(
            value.isEmpty ? '—' : value,
            style: context.text.bodyMedium,
          ),
        ),
      ],
    );
  }
}

/// بندُ إعدادٍ — أيقونةٌ وعنوانٌ وسطرٌ يقول ما خلفه.
@immutable
class _Setting {
  const _Setting({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
    this.value,
  });

  final AppIcons icon;
  final String title;

  /// ما يجري خلف البند — لا إعادةُ صياغةٍ لعنوانه.
  final String description;

  final VoidCallback onTap;

  /// القيمةُ الحالية حيث لها قيمةٌ تُرى — حجمُ الخط مثلاً.
  final String? value;
}

class _SettingCard extends StatelessWidget {
  const _SettingCard({required this.setting});

  final _Setting setting;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final tk = context.tokens;

    return AppCard(
      onTap: setting.onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: tk.brandSurface,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Center(
              child: AppIcon(setting.icon, size: 18, color: cs.primary),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        setting.title,
                        style: context.text.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (setting.value != null) ...[
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        setting.value!,
                        style: context.text.labelMedium
                            ?.copyWith(color: cs.primary),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  setting.description,
                  style: context.text.bodySmall?.copyWith(color: tk.hint),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          AppIcon(AppIcons.chevronForwardRtl, size: 16, color: tk.hint),
        ],
      ),
    );
  }
}
