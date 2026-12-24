import 'package:flutter/material.dart';
import 'package:tawrid_app/app/theme/app_spacing.dart';
import 'package:tawrid_app/app/theme/app_tokens_ext.dart';
import 'package:tawrid_app/shared/ui/ui.dart';

// معرض نظام التصميم — مرجع حي لكل المكوّنات بترتيب البناء (ذرّات ← بطاقات).
// للمعاينة أثناء التطوير: GoRoute إلى TRoutes.devGallery.
class DesignGalleryPage extends StatefulWidget {
  const DesignGalleryPage({super.key});

  @override
  State<DesignGalleryPage> createState() => _DesignGalleryPageState();
}

class _DesignGalleryPageState extends State<DesignGalleryPage> {
  int _qty = 20;
  int _chip = 0;
  bool _govExpanded = true;
  bool _itemSelected = true;
  final Set<String> _cities = {'سراقب'};

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      appBar: const InnerTopBar(title: 'نظام التصميم'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          AppSpacing.md,
          AppSpacing.page,
          AppSpacing.x3l,
        ),
        children: [
          _section(context, 'الألوان'),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              _swatch(context, 'أساسي', context.colors.primary),
              _swatch(context, 'داكن', t.brandDeep),
              _swatch(context, 'سطح العلامة', t.brandSurface),
              _swatch(context, 'ذهبي', t.gold),
              _swatch(context, 'نجاح', t.success),
              _swatch(context, 'تحذير', t.warning),
              _swatch(context, 'خطأ', t.danger),
            ],
          ),

          _section(context, 'الخطوط'),
          Text('عنوان رئيسي ٢٢', style: context.text.displayMedium),
          Text('عنوان قسم ١٨', style: context.text.titleLarge),
          Text('عنوان عنصر ١٦', style: context.text.titleMedium),
          Text('نص أساسي ١٤', style: context.text.bodyMedium),
          Text('نص مساعد ١٢', style: context.text.bodySmall),
          Text('بيانات ثانوية ١١', style: context.text.labelSmall),
          Text('٣٢٤٬٠٠٠ ل.س — سعر وأرقام', style: context.priceBrandStyle),

          _section(context, 'الأزرار'),
          AppButton(label: 'أساسي', onPressed: () {}),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: 'ثانوي',
            variant: AppButtonVariant.outline,
            onPressed: () {},
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: 'نصي',
            variant: AppButtonVariant.text,
            onPressed: () {},
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: 'تحذيري',
            variant: AppButtonVariant.danger,
            onPressed: () {},
          ),
          const SizedBox(height: AppSpacing.sm),
          const AppButton(label: 'معطل', onPressed: null),
          const SizedBox(height: AppSpacing.sm),
          AppButton(label: 'تحميل', loading: true, onPressed: () {}),

          _section(context, 'حقول الإدخال'),
          const AppTextField(label: 'رقم الهاتف', hint: 'أدخل رقم الهاتف'),

          _section(context, 'شريط البحث'),
          AppSearchBar(
            hint: 'ابحث عن دواء، مادة فعالة، أو مستودع…',
            onScanTap: () {},
          ),

          _section(context, 'الشارات'),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: const [
              StatusBadge(label: 'مكتمل', tone: StatusTone.success),
              StatusBadge(label: 'قيد التجهيز', tone: StatusTone.brand),
              StatusBadge(label: 'بانتظار الرد', tone: StatusTone.warning),
              StatusBadge(label: 'مرفوض', tone: StatusTone.danger),
              StatusBadge(label: 'مسودة'),
              BonusBadge(label: 'بونص ١٠ + ٢'),
            ],
          ),

          _section(context, 'شرائح الفلترة'),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final (i, label) in [
                'الكل',
                'عروض البونص',
                'الأحدث',
              ].indexed)
                AppFilterChip(
                  label: label,
                  selected: _chip == i,
                  onTap: () => setState(() => _chip = i),
                ),
              AppFilterChip(label: 'قابلة للإزالة', onRemoved: () {}),
            ],
          ),

          _section(context, 'منتقي الكمية'),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: QuantityStepper(
              value: '$_qty',
              onIncrement: () => setState(() => _qty++),
              onDecrement: () => setState(() => _qty = _qty > 0 ? _qty - 1 : 0),
            ),
          ),

          _section(context, 'زر السلة'),
          Row(
            children: [
              CartButton(count: 0, onTap: () {}),
              const SizedBox(width: AppSpacing.lg),
              CartButton(count: 3, onTap: () {}),
              const SizedBox(width: AppSpacing.lg),
              CartButton(count: 128, onTap: () {}),
            ],
          ),

          _section(context, 'انتظار الأزرار (نقاط)'),
          Row(
            children: [
              AppButton(
                label: 'أضف للسلة',
                fullWidth: false,
                compact: true,
                loading: true,
                onPressed: () {},
              ),
              const SizedBox(width: AppSpacing.lg),
              AppButton(
                label: 'حفظ',
                fullWidth: false,
                loading: true,
                onPressed: () {},
              ),
            ],
          ),

          _section(context, 'أزرار أيقونة دائرية'),
          Row(
            children: [
              CircleIconButton(icon: AppIcons.search, onTap: () {}),
              const SizedBox(width: AppSpacing.lg),
              CircleIconButton(
                  icon: AppIcons.warehouse, bordered: true, onTap: () {}),
              const SizedBox(width: AppSpacing.lg),
              CircleIconButton(icon: AppIcons.sliders, bordered: true, onTap: () {}),
            ],
          ),

          _section(context, 'عدادات الملخص'),
          Row(
            children: [
              Expanded(
                child: SummaryCounter(
                  value: '٥',
                  label: 'طلبات جديدة',
                  icon: AppIcons.clipboardList,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: SummaryCounter(
                  value: '٣',
                  label: 'عروض فعالة',
                  icon: AppIcons.tag,
                ),
              ),
            ],
          ),

          _section(context, 'عدادات بمؤشّر اتّجاه'),
          Row(
            children: [
              Expanded(
                child: SummaryCounter(
                  value: '١٢',
                  label: 'طلبية هذا الأسبوع',
                  icon: AppIcons.clock,
                  delta: 25,
                  deltaTooltip: 'مقارنةً بالأسبوع السابق (٩ طلبيات)',
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: SummaryCounter(
                  value: '٤',
                  label: 'طلبية هذا الأسبوع',
                  icon: AppIcons.clock,
                  delta: -40,
                ),
              ),
            ],
          ),

          _section(context, 'مخطّط الأعمدة'),
          AppCard(
            child: AppBarChart(
              bars: [
                for (var i = 0; i < 14; i++)
                  ChartBar(
                    // قيمٌ ثابتةٌ لا عشوائية: المعرضُ يُقارَن بلقطةٍ سابقة.
                    value: [3, 5, 2, 0, 7, 4, 6, 1, 8, 3, 5, 9, 2, 6][i],
                    label: '${i + 1}',
                    emphasized: i == 13,
                    tooltip: 'اليوم ${i + 1}',
                  ),
              ],
            ),
          ),

          _section(context, 'شريط المسار'),
          AppCard(
            child: AppPipelineBar(
              segments: [
                PipelineSegment(
                  label: 'بانتظار التأكيد',
                  count: 5,
                  color: context.tokens.warning,
                ),
                PipelineSegment(
                  label: 'قيد التجهيز',
                  count: 3,
                  color: context.colors.primary,
                ),
                PipelineSegment(
                  label: 'مشحونة',
                  count: 2,
                  color: context.tokens.gold,
                ),
              ],
            ),
          ),

          _section(context, 'بطاقة العرض — الحالات'),
          for (final status in OfferCardStatus.values) ...[
            OfferCard(
              title: 'حزمة المضادات الحيوية',
              itemsPreview: 'أموكسيسيلين ٥٠٠ · سيفترياكسون ١غ · +٣ أصناف',
              warehouse: 'مستودع الشفاء — دمشق',
              expiryText: status == OfferCardStatus.expiring
                  ? 'ينتهي خلال ٣ أيام'
                  : 'ينتهي في ٣٠ ذو الحجة',
              minOrderText: '٥ أصناف · الحد الأدنى: ٢٠ عبوة لكل صنف',
              totalPrice: '٣٢٤٬٠٠٠ ل.س',
              status: status,
              statusLabel: status == OfferCardStatus.bonus
                  ? 'بونص ١٠ + ٢'
                  : null,
              onAdd: () {},
              onDetails: () {},
            ),
            const SizedBox(height: AppSpacing.md),
          ],

          _section(context, 'بطاقة الطلب'),
          OrderCard(
            title: 'طلب رقم TW-1024',
            subtitle: 'مستودع الشفاء — دمشق',
            metaText: 'أُنشئ في ١٢ ذو القعدة · ٨ أصناف',
            price: '٤٨٥٬٠٠٠ ل.س',
            statusLabel: 'قيد التجهيز',
            onDetails: () {},
          ),

          _section(context, 'صف صنف العرض'),
          const OfferItemRow(
            name: 'أموكسيسيلين ٥٠٠ ملغ',
            form: 'كبسول · ٢٠ كبسولة بالعبوة',
            unitPrice: '١٢٬٥٠٠ ل.س',
            bonusLabel: 'بونص ١٠ + ٢',
            availableText: 'الكمية المتاحة: ٢٠٠ عبوة',
          ),
          const SizedBox(height: AppSpacing.md),
          OfferItemRow(
            name: 'أموكسيسيلين ٥٠٠ ملغ',
            form: 'كبسول · ٢٠ كبسولة بالعبوة',
            unitPrice: '١٢٬٥٠٠ ل.س',
            bonusLabel: 'بونص ١٠ + ٢',
            mode: OfferItemRowMode.edit,
            onEdit: () {},
            onDelete: () {},
          ),
          const SizedBox(height: AppSpacing.md),
          OfferItemRow(
            name: 'أموكسيسيلين ٥٠٠ ملغ',
            form: 'كبسول · ٢٠ كبسولة بالعبوة',
            unitPrice: '١٢٬٥٠٠ ل.س',
            bonusLabel: 'بونص ١٠ + ٢',
            availableText: 'الكمية المتاحة: ٢٠٠ عبوة',
            mode: OfferItemRowMode.select,
            selected: _itemSelected,
            onSelectedChanged: (v) => setState(() => _itemSelected = v),
          ),

          _section(context, 'الحالات'),
          UiEmpty(
            description: 'جرّب تعديل كلمات البحث أو إزالة بعض الفلاتر',
            actionLabel: 'مسح الفلاتر',
            onAction: () {},
          ),
          UiError(onRetry: () {}),
          const OfferCardSkeleton(),

          _section(context, 'بطاقة عرض المستودع'),
          WarehouseOfferCard(
            title: 'حزمة المضادات الحيوية',
            itemsText: '٥ أصناف · بونص أصناف + ٥٪ على كامل العرض',
            expiryText: 'ينتهي في ٣٠ ذو الحجة ١٤٤٧',
            statusLabel: 'منشور',
            lastUpdateText: 'آخر تحديث: اليوم',
            onEdit: () {},
            onStop: () {},
          ),

          _section(context, 'بطاقة طلب تسعير'),
          TenderCard(
            title: 'طلب تسعير — أدوية القلب',
            itemsText: '٦ أصناف مطلوبة · كميات محددة',
            deadlineText: 'استقبال العروض حتى بعد غدٍ ٦ مساءً',
            deliveryText: 'التسليم: إدلب — سراقب',
            statusLabel: 'مفتوحة',
            offersCountLabel: '٤ عروض مستلمة',
            onCompare: () {},
          ),

          _section(context, 'منتقي مناطق التغطية'),
          GovernorateRow(
            name: 'إدلب',
            selection: _cities.isEmpty
                ? AppCheckState.none
                : (_cities.length == 3
                      ? AppCheckState.all
                      : AppCheckState.partial),
            countLabel: '${_cities.length} من ٣',
            expanded: _govExpanded,
            onTap: () => setState(() => _govExpanded = !_govExpanded),
            onCheckboxTap: () => setState(
              () => _cities.length == 3
                  ? _cities.clear()
                  : _cities.addAll(['سراقب', 'معرة النعمان', 'أريحا']),
            ),
          ),
          if (_govExpanded)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.xs,
              ),
              child: Column(
                children: [
                  for (final city in ['سراقب', 'معرة النعمان', 'أريحا'])
                    CityRow(
                      name: city,
                      selected: _cities.contains(city),
                      onTap: () => setState(
                        () => _cities.contains(city)
                            ? _cities.remove(city)
                            : _cities.add(city),
                      ),
                    ),
                ],
              ),
            ),

          // ── مكوّنات سطح المكتب (المرحلة ١) ─────────────────────────
          _section(context, 'شريط الأوامر — سطح المكتب'),
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: context.colors.outline),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            clipBehavior: Clip.antiAlias,
            child: AppCommandBar(
              crumbs: [
                Crumb('الطلبات', onTap: () {}),
                const Crumb('طلب رقم ١٢٤٨'),
              ],
              status: const StatusBadge(
                label: 'جديد',
                tone: StatusTone.warning,
              ),
              showRefresh: true,
              onRefresh: () => AppToast.info(context, 'حُدِّثت البيانات'),
              actions: [
                AppToolbarButton(
                  label: 'تصدير',
                  icon: AppIcons.fileText,
                  shortcut: 'Ctrl+P',
                  onPressed: () {},
                ),
                AppToolbarButton(
                  label: 'تأكيد الطلب',
                  icon: AppIcons.check,
                  primary: true,
                  onPressed: () {},
                ),
                const AppToolbarButton(
                  label: 'إلغاء',
                  icon: AppIcons.x,
                  danger: true,
                  tooltip: 'لا يُلغى بعد التأكيد',
                  onPressed: null,
                ),
              ],
            ),
          ),

          _section(context, 'مسار التنقّل'),
          AppBreadcrumb(
            crumbs: [
              Crumb('أدويتي', onTap: () {}),
              Crumb('الكتالوج العام', onTap: () {}),
              const Crumb('أموكسيسيلين ٥٠٠'),
            ],
          ),

          _section(context, 'التوست — نغماته الأربع'),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              AppButton(
                label: 'نجاح',
                compact: true,
                fullWidth: false,
                onPressed: () => AppToast.success(context, 'حُفظ العرض'),
              ),
              AppButton(
                label: 'خطأ',
                compact: true,
                fullWidth: false,
                variant: AppButtonVariant.danger,
                onPressed: () =>
                    AppToast.error(context, 'تعذّر الاتصال بالخادم'),
              ),
              AppButton(
                label: 'تحذير',
                compact: true,
                fullWidth: false,
                variant: AppButtonVariant.outline,
                onPressed: () =>
                    AppToast.warning(context, 'ثلاثة أصناف بلا سعر'),
              ),
              AppButton(
                label: 'مع إجراء',
                compact: true,
                fullWidth: false,
                variant: AppButtonVariant.tonal,
                onPressed: () => AppToast.show(
                  context,
                  'حُذف الصنف',
                  actionLabel: 'تراجع',
                  onAction: () {},
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              'على الهاتف يعود التوست SnackBar — الاصطلاح الصحيح هناك.',
              style: context.text.labelSmall
                  ?.copyWith(color: context.tokens.hint),
            ),
          ),

          _section(context, 'شريط الحالة'),
          const AppStatusBar(),

          _section(context, 'الاختصارات'),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final sc in kAppShortcuts)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    KeyCapLabel(sc.keyLabel),
                    const SizedBox(width: AppSpacing.xs),
                    Text(sc.label, style: context.text.labelSmall),
                  ],
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: AppButton(
              label: 'افتح مفتاح الاختصارات (F1)',
              variant: AppButtonVariant.outline,
              compact: true,
              onPressed: () => showAppShortcutsHelp(context),
            ),
          ),

          _section(context, 'الأسطح — حوارٌ وقائمةٌ ولوح'),
          Text(
            'على الهاتف تعود هذه الثلاثة أوراقاً صاعدة — نداءٌ واحد '
            'والشكلُ يُختار بحسب المنصّة.',
            style: context.text.labelSmall
                ?.copyWith(color: context.tokens.hint),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              AppButton(
                label: 'حوار تأكيد',
                compact: true,
                fullWidth: false,
                variant: AppButtonVariant.outline,
                onPressed: () async {
                  final ok = await AppDialog.confirm(
                    context,
                    title: 'إيقاف العرض',
                    message:
                        'لن تراه الصيدليات بعد الإيقاف، ولا يمكن التراجع عنه.',
                    confirmLabel: 'إيقاف',
                    cancelLabel: 'تراجع',
                    danger: true,
                  );
                  if (context.mounted) {
                    AppToast.info(context, ok ? 'أُوقف' : 'تُرك كما هو');
                  }
                },
              ),
              AppButton(
                label: 'حوار إدخال',
                compact: true,
                fullWidth: false,
                variant: AppButtonVariant.outline,
                onPressed: () async {
                  final v = await AppDialog.prompt(
                    context,
                    title: 'تعيين كلمة مرور',
                    message: 'كلمة مرور جديدة للموظّف.',
                    hint: '٦ أحرف على الأقل',
                    obscureText: true,
                    confirmLabel: 'تعيين',
                    note: 'الجلسة الحالية تبقى صالحة بعد التغيير.',
                    validate: (x) =>
                        x.length < 6 ? 'لا تقلّ عن ٦ أحرف' : null,
                  );
                  if (context.mounted && v != null) {
                    AppToast.success(context, 'عُيِّنت كلمة المرور');
                  }
                },
              ),
              Builder(
                builder: (btnContext) => AppButton(
                  label: 'قائمة أوامر',
                  compact: true,
                  fullWidth: false,
                  variant: AppButtonVariant.outline,
                  onPressed: () => showAppMenu(
                    btnContext,
                    title: 'خيارات الطلب',
                    anchorContext: btnContext,
                    items: [
                      AppMenuItem(
                        label: 'مراسلة الصيدلية',
                        icon: AppIcons.messageSquare,
                        shortcut: 'Ctrl+M',
                        onTap: () => AppToast.info(context, 'فُتحت المحادثة'),
                      ),
                      AppMenuItem(
                        label: 'تصدير PDF',
                        icon: AppIcons.fileText,
                        shortcut: 'Ctrl+P',
                        onTap: () => AppToast.info(context, 'يُصدَّر…'),
                      ),
                      const AppMenuItem.separator(),
                      const AppMenuItem(
                        label: 'إلغاء الطلبية',
                        icon: AppIcons.x,
                        danger: true,
                        onTap: null,
                        disabledReason: 'لا يُلغى بعد التأكيد',
                      ),
                    ],
                  ),
                ),
              ),
              AppButton(
                label: 'لوح جانبي',
                compact: true,
                fullWidth: false,
                variant: AppButtonVariant.outline,
                onPressed: () => showAppSidePanel<void>(
                  context,
                  title: 'تصفية',
                  subtitle: 'لا يحجب ما يُصفّيه',
                  builder: (_) => ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      for (final c in const [
                        'الفارابي',
                        'تاميكو',
                        'ابن الهيثم',
                        'أورينت',
                      ])
                        Padding(
                          padding:
                              const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: AppCard(child: Text(c)),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          // الزرّ الأيمن على البطاقة — مدخلُ السياق في ويندوز.
          AppContextMenu(
            title: 'خيارات الصنف',
            itemsBuilder: () => [
              AppMenuItem(
                label: 'تعديل السعر',
                icon: AppIcons.pencil,
                onTap: () => AppToast.info(context, 'تعديل السعر'),
              ),
              const AppMenuItem.separator(),
              AppMenuItem(
                label: 'إزالة من أدويتي',
                icon: AppIcons.x,
                danger: true,
                onTap: () => AppToast.warning(context, 'أُزيل الصنف'),
              ),
            ],
            child: AppCard(
              child: Row(
                children: [
                  Expanded(
                    child: Text('أموكسيسيلين ٥٠٠ ملغ',
                        style: context.text.titleSmall),
                  ),
                  Text('اضغط بالزرّ الأيمن',
                      style: context.text.labelSmall
                          ?.copyWith(color: context.tokens.hint)),
                ],
              ),
            ),
          ),

          _section(context, 'جدول البيانات — فرزٌ وتحديدٌ ولوحة مفاتيح'),
          Text(
            'انقر الترويسة لتفرز · نقرةٌ تُحدّد و Ctrl و Shift تُوسّعان · '
            'نقرتان تفتحان · الزرّ الأيمن قائمة · ↑↓ و Enter و Ctrl+A.',
            style: context.text.labelSmall
                ?.copyWith(color: context.tokens.hint),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 260,
            child: AppDataTable<_GalleryRow>(
              rows: _galleryRows,
              rowId: (r) => r.code,
              onActivate: (r) => AppToast.info(context, 'فُتح ${r.name}'),
              contextMenuItems: (r) => [
                AppMenuItem(
                  label: 'تعديل السعر',
                  icon: AppIcons.pencil,
                  onTap: () => AppToast.info(context, 'تعديل ${r.name}'),
                ),
                const AppMenuItem.separator(),
                AppMenuItem(
                  label: 'إزالة',
                  icon: AppIcons.x,
                  danger: true,
                  onTap: () => AppToast.warning(context, 'أُزيل ${r.name}'),
                ),
              ],
              bulkActionsBuilder: (sel, clear) => AppTableBulkBar(
                count: sel.length,
                onClear: clear,
                actions: [
                  AppToolbarButton(
                    label: 'تصدير المحدَّد',
                    icon: AppIcons.fileText,
                    onPressed: () =>
                        AppToast.info(context, 'تصدير ${sel.length}'),
                  ),
                ],
              ),
              columns: [
                AppTableColumn<_GalleryRow>(
                  header: 'الصنف',
                  flex: 3,
                  sortBy: (r) => r.name,
                  cell: (_, r) => Text(r.name),
                ),
                AppTableColumn<_GalleryRow>(
                  header: 'الشركة',
                  flex: 2,
                  sortBy: (r) => r.company,
                  cell: (_, r) => Text(r.company),
                ),
                AppTableColumn<_GalleryRow>(
                  header: 'كود',
                  width: 90,
                  sortBy: (r) => r.code,
                  cell: (ctx, r) => Text(r.code,
                      style: ctx.text.labelSmall
                          ?.copyWith(color: ctx.tokens.hint)),
                ),
                AppTableColumn<_GalleryRow>(
                  header: 'السعر',
                  flex: 1,
                  numeric: true,
                  sortBy: (r) => r.price,
                  cell: (ctx, r) => r.price == null
                      ? Text('بلا سعر',
                          style: ctx.text.labelSmall
                              ?.copyWith(color: ctx.tokens.hint))
                      : Text('${r.price}'),
                ),
              ],
            ),
          ),

          _section(context, 'التقسيم رئيسي/تفاصيل'),
          SizedBox(
            height: 220,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: context.colors.outline),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: AppSplitView(
                  breakpoint: 0,
                  master: ColoredBox(
                    color: context.tokens.surfaceAlt.withValues(alpha: 0.5),
                    child: Center(
                      child: Text('القائمة', style: context.text.titleSmall),
                    ),
                  ),
                  detail: const AppSplitPlaceholder(),
                ),
              ),
            ),
          ),

          _section(context, 'الأيقونات'),
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.lg,
            children: [
              for (final icon in AppIcons.values)
                AppIcon(icon, size: 24, color: context.colors.onSurface),
            ],
          ),
        ],
      ),
    );
  }

  Widget _section(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.x2l, bottom: AppSpacing.md),
    child: Text(title, style: context.text.titleLarge),
  );

  Widget _swatch(BuildContext context, String label, Color color) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 64,
        height: 40,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: context.colors.outline),
        ),
      ),
      const SizedBox(height: AppSpacing.xs),
      Text(label, style: context.text.labelSmall),
    ],
  );
}

/// صفٌّ وهميّ لعيّنة الجدول في المعرض.
class _GalleryRow {
  const _GalleryRow(this.name, this.company, this.code, this.price);
  final String name;
  final String company;
  final String code;
  final int? price;
}

const _galleryRows = [
  _GalleryRow('أموكسيسيلين ٥٠٠', 'الفارابي', 'SK-1042', 12500),
  _GalleryRow('باراسيتامول ١غ', 'تاميكو', 'SK-2210', 3200),
  _GalleryRow('أوميبرازول ٢٠', 'ابن الهيثم', 'SK-0871', null),
  _GalleryRow('ميتفورمين ٨٥٠', 'أورينت', 'SK-3390', 8100),
  _GalleryRow('أزيثرومايسين ٥٠٠', 'الفارابي', 'SK-5512', 21000),
];
