import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tawrid_app/app/router/routes.dart';
import 'package:tawrid_app/app/theme/app_spacing.dart';
import 'package:tawrid_app/app/theme/app_tokens_ext.dart';
import 'package:tawrid_app/core/network/api_exception.dart';
import 'package:tawrid_app/models/warehouse_medicine_models.dart';
import 'package:tawrid_app/repositories/warehouse_medicine_repository.dart';
import 'package:tawrid_app/repositories/warehouse_profile_repository.dart';
import 'package:tawrid_app/shared/ui/ui.dart';
import 'package:tawrid_app/shared/widgets/barcode_scanner_page.dart';
import 'package:tawrid_app/shared/utils/money.dart';
import 'package:tawrid_app/shared/widgets/app_states.dart';
import 'package:tawrid_app/core/state/inventory_revision.dart';
import 'package:tawrid_app/shared/utils/export.dart';

// أدوية مستودعي (Figma: المستودع / أدوية مستودعي).
//
// قائمة أصناف لا مخزون بكميات. لكل صنف **سعر اختياري**: الصنف المسعَّر يظهر
// للصيدليات في البحث المقارن كـ«تسعير مباشر»، وغير المسعَّر يبقى بياناً
// تعريفياً تُبنى عليه العروض فقط. الكميات تبقى داخل كل عرض بيع.
class WhMedicinesPage extends ConsumerStatefulWidget {
  const WhMedicinesPage({super.key});

  @override
  ConsumerState<WhMedicinesPage> createState() => _WhMedicinesPageState();
}

class _WhMedicinesPageState extends ConsumerState<WhMedicinesPage> {
  List<WarehouseMedicine>? _items;
  bool _loading = true;
  ApiException? _error;

  /// ما استقرّ عليه البحث وذهب به إلى الخادم.
  String _query = '';

  /// ما في الحقل الآن — يُرشِّح المحمَّل فوراً قبل أن يردّ الخادم.
  ///
  /// البحثان ليسا بديلين: المحلّي يُجيب في الإطار نفسه على ما بين يديك،
  /// والخادمي وحده يرى بقيّة المستودع. فيبدأ الترشيح مع أول حرف، ثم
  /// تحلّ نتيجة الخادم محلّه بعد المهلة.
  String _liveQuery = '';

  Timer? _debounce;

  /// شركةٌ مختارة للفلترة — فارغةٌ تعني «كل الشركات».
  String? _company;

  /// شركاتُ المستودع كلّه مع عدد أصناف كلٍّ منها.
  List<MedicineCompany> _companies = const [];

  /// التمرير: الجلب يبدأ قبل بلوغ النهاية بمسافة شاشةٍ تقريباً، فلا
  /// يرى المستخدم فراغاً ينتظره.
  final _scroll = ScrollController();
  static const double _loadMoreThreshold = 700;

  /// كم صنفاً في المستودع كلّه — لا كم حُمِّل.
  int _total = 0;

  /// جلب الصفحة التالية جارٍ — يمنع إطلاق طلبين على نفس الإزاحة.
  bool _loadingMore = false;

  /// أخفقت آخرُ محاولة.
  ///
  /// يُغيّر نصَّ المخرج اليدوي: «أعد المحاولة» تقول ما جرى، و«تحميل
  /// الباقي» تُخفيه فيظنّ صاحبُه أن ما بقي لا شيء.
  bool _loadMoreFailed = false;

  /// شبكةٌ أم قائمة. الشبكة افتراض سطح المكتب: أربعمئة صنفٍ في عمودٍ
  /// واحد تمريرٌ لا ينتهي، وفي شبكةٍ لمحةٌ واحدة.
  bool _grid = true;

  static const int _pageSize = 60;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _load();
    _loadCompanies();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  /// يجلب الصفحة التالية حين تقترب النهاية.
  ///
  /// كان الباقي خلف زرّ «عرض N صنفاً إضافياً» يُضغط ستّ مرّات لبلوغ
  /// أربعمئة صنف. والحارس في `_loadMore` نفسه يمنع طلبين على إزاحةٍ
  /// واحدة، فلا يضرّ إطلاقُه مع كل إطار تمرير.
  void _onScroll() {
    if (!_scroll.hasClients) return;

    // بعد إخفاقٍ يُترك القرارُ لصاحبه: لولا ذلك لأعاد التمريرُ
    // الطلبَ مع كلِّ إطار، فيُغرَق الخادمُ وتتوالى رسائلُ الخطأ.
    if (_loadMoreFailed) return;

    final remaining = _scroll.position.maxScrollExtent - _scroll.position.pixels;
    if (remaining <= _loadMoreThreshold) _loadMore();
  }

  Future<void> _loadCompanies() async {
    try {
      final list =
          await ref.read(warehouseMedicineRepositoryProvider).getCompanies();
      if (!mounted) return;
      setState(() => _companies = list);
    } catch (_) {
      // قائمةُ شركاتٍ تعذّرت لا تُسقط الشاشة: الأصناف هي المقصود،
      // وشريط الفلترة يختفي وحده حين تكون فارغة.
    }
  }

  Future<void> _load({bool silent = false}) async {
    setState(() {
      if (!silent) _loading = true;
      _error = null;
    });
    try {
      final page = await ref
          .read(warehouseMedicineRepositoryProvider)
          .getMinePage(search: _query, company: _company, limit: _pageSize);
      if (!mounted) return;
      setState(() {
        _items = page.items;
        _total = page.total;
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

  /// يجلب الصفحة التالية ويُلحقها.
  ///
  /// كانت القائمة تقف عند خمسين صنفاً بلا أن تقول إنها وقفت: الباقي
  /// موجودٌ في الخادم ولا سبيل إليه من الشاشة.
  Future<void> _loadMore() async {
    final loaded = _items;
    if (_loadingMore || loaded == null || loaded.length >= _total) return;

    setState(() {
      _loadingMore = true;
      _loadMoreFailed = false;
    });
    try {
      final page = await ref
          .read(warehouseMedicineRepositoryProvider)
          .getMinePage(
            search: _query,
            company: _company,
            limit: _pageSize,
            offset: loaded.length,
          );
      if (!mounted) return;
      setState(() {
        // الإلحاق على ما في الحالة الآن لا على نسخةٍ قديمة: الحذف أو
        // التسعير قد يجري أثناء الطلب.
        _items = [...(_items ?? const []), ...page.items];
        _total = page.total;
        _loadingMore = false;
      });

      // يُسأل التمريرُ ثانيةً بعد نموّ القائمة.
      //
      // مستمعُ التمرير يُنبَّه بتغيّر الإزاحة لا بتغيّر الامتداد. ومن
      // بلغ القاعَ ثم نمت القائمةُ تحته يبقى واقفاً حيث هو بلا حدثِ
      // تمريرٍ جديد — فتتوقّف السلسلة ويظهر المخرجُ اليدوي كأنّ
      // التمريرَ لا يعمل. والسؤالُ هنا يستأنفها ما دام قريباً من
      // القاع، ويكفّ متى ابتعد.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onScroll();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingMore = false;
        _loadMoreFailed = true;
      });
      AppToast.error(context, ApiException.from(e).message);
    }
  }

  void _onSearchChanged(String v) {
    // ── محلّيٌّ فوراً ───────────────────────────────────────────────
    // الترشيح على ما حُمِّل يُجيب في الإطار نفسه، فتبدأ القائمة تضيق
    // مع أول حرف بدل أن تجمد نصف ثانيةٍ تنتظر الشبكة.
    setState(() => _liveQuery = v);

    _debounce?.cancel();
    // ── ثم خادميٌّ بعد المهلة ──────────────────────────────────────
    // وهو وحده يرى بقيّة المستودع: المحمَّل ستّون من أربعمئة، والصنف
    // المطلوب غالباً ليس فيها. ونصف ثانية لأن كتابة اسم دواء عربي
    // لا تستحق رحلة شبكة لكل حرف.
    _debounce = Timer(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      setState(() => _query = v);
      _load(silent: true);
    });
  }

  /// يختار شركةً للفلترة — أو يُلغي الاختيار بالضغط على المختارة.
  void _pickCompany(String? name) {
    if (_company == name) name = null;
    setState(() => _company = name);
    _load(silent: true);
  }

  /// ما يُعرَض الآن: المحمَّل مرشَّحاً بما في حقل البحث.
  ///
  /// يصير بلا أثرٍ متى ردّ الخادم — نتيجته مطابقةٌ أصلاً — فدوره
  /// اللحظات التي تسبق ردّه، وهي اللحظات التي تُقاس بها سرعة الشاشة.
  List<WarehouseMedicine> _visible() {
    final items = _items ?? const <WarehouseMedicine>[];
    final q = _liveQuery.trim().toLowerCase();
    if (q.isEmpty) return items;

    bool hit(String? v) => v != null && v.toLowerCase().contains(q);

    return items
        .where((m) =>
            hit(m.displayName) ||
            hit(m.genericName) ||
            hit(m.manufacturerName) ||
            hit(m.sakoCode))
        .toList();
  }

  Future<void> _remove(WarehouseMedicine m) async {
    final ok = await AppDialog.confirm(
      context,
      title: 'إزالة من أدويتي',
      message: 'سيُزال «${m.displayName}» من قائمة أدوية مستودعك. لا يؤثر '
          'ذلك في العروض المنشورة التي تضمّه.',
      confirmLabel: 'إزالة',
      cancelLabel: 'تراجع',
      danger: true,
    );
    if (!ok) return;

    try {
      await ref.read(warehouseMedicineRepositoryProvider).remove(m.id);
      if (!mounted) return;
      AppSnackbar.success(context, 'أُزيل الدواء من قائمتك');
      await _load(silent: true);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, ApiException.from(e).message);
    }
  }

  // تحرير السعر في حوار صغير: الحقل وحده هو القرار ولا يستحق شاشة.
  // إفراغ الحقل يسحب السعر — يختفي الصنف من بحث الصيدليات ويبقى في قائمتك.
  Future<void> _editPrice(WarehouseMedicine m) async {
    final controller = TextEditingController(
      // لا تدوير: السعر ٢٫٢٥ كان يُعرَض «2»، فيكفي ضغط «حفظ» ليصير اثنين.
      text: m.price == null ? '' : formatForInput(m.price!),
    );

    final result = await showDialog<_PriceResult>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(m.price == null ? 'إضافة سعر' : 'تعديل السعر'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(m.displayName, style: Theme.of(ctx).textTheme.titleSmall),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: controller,
              label: 'سعر الوحدة (${currencySymbol(m.currency)})',
              hint: m.currency == 'SYP' ? '12500' : '2.25',
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              // مستودعٌ بعملة غير عملة النشرة لا اشتقاق له أصلاً، فوعدُه
              // بـ«سعر تقديري» عند الإفراغ كذب: الصنف يعود بلا سعر.
              m.needsManualPrice
                  ? 'أسعارك بـ${currencyName(m.currency)} والنشرة الوطنية '
                        'بالليرة، فلا يُشتقّ سعر تقديري — إفراغ الحقل يترك '
                        'الصنف بلا سعر في بحث الصيدليات.'
                  : 'اتركه فارغاً ليعود السعر إلى التقديري (٧٤٪ من سعر '
                        'المستهلك في النشرة).',
              style: Theme.of(ctx).textTheme.labelSmall,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('تراجع'),
          ),
          FilledButton(
            onPressed: () {
              if (controller.text.trim().isEmpty) {
                Navigator.pop(ctx, const _PriceResult(null));
                return;
              }
              // الفاصلة عشريةٌ لا تُحذَف: `replaceAll(',', '')` كان
              // يحوّل «٣,٥» إلى «٣٥» — عشرةَ أضعاف ما قصده صاحبه،
              // ويذهب إلى الصيدليات بلا تنبيه.
              final value = parseDecimalInput(controller.text);
              if (value == null || value <= 0) {
                AppSnackbar.error(ctx, 'أدخل سعراً أكبر من صفر');
                return;
              }
              Navigator.pop(ctx, _PriceResult(value));
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );

    controller.dispose();
    if (result == null) return;

    try {
      await ref
          .read(warehouseMedicineRepositoryProvider)
          .setPrice(m.id, result.value);
      if (!mounted) return;
      AppSnackbar.success(
        context,
        result.value == null ? 'سُحب سعر الصنف' : 'حُفظ السعر',
      );
      await _load(silent: true);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, ApiException.from(e).message);
    }
  }

  // الماسح حقيقي (mobile_scanner): يُعيد الرمز نصاً فنمرّره إلى البحث
  // نفسه — الباركود مجرّد طريقة أسرع لكتابة ما يُبحث عنه.
  Future<void> _scanBarcode() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const BarcodeScannerPage()),
    );
    if (code == null || code.isEmpty || !mounted) return;
    // لا حقل نصّي مرتبط — يُمرَّر الرمز مباشرة إلى البحث.
    _onSearchChanged(code);
  }

  @override
  Widget build(BuildContext context) {
    // مخزونٌ تغيّر من شاشة الاستيراد — تُعاد القائمة بهدوء بلا مؤشّر
    // تحميلٍ يقطع ما يقرأه المستخدم.
    ref.listen(inventoryRevisionProvider, (_, _) => _load(silent: true));

    final cs = context.colors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('أدوية مستودعي'),
        actions: [
          // التصدير أوّل الإجراءات: قائمةُ أسعارٍ تُرسَل إلى صيدليةٍ أو
          // تُراجَع في Excel هي أكثر ما يُطلَب من هذه الشاشة.
          ExportButton<WarehouseMedicine>(
            compact: true,
            fileName: 'أدويتي',
            title: 'أدوية مستودعي',
            // اسم المستودع في ترويسة الـPDF: التقرير يُرسَل إلى صيدلية
            // أو يُطبَع، وأول سؤالٍ عنه «من أصدره؟» — والشعار شعارُ
            // المنصّة لا شعارُ المستودع.
            issuer: ref.watch(warehouseMeProvider).value?.warehouseName,
            sheetName: 'أدويتي',
            facts: [
              (label: 'عدد الأصناف', value: '${(_items ?? const []).length}'),
              if (_company != null) (label: 'الشركة', value: _company!),
              if (_query.trim().isNotEmpty)
                (label: 'البحث', value: _query.trim()),
            ],
            columns: _medicineColumns(),
            rows: _items ?? const [],
            // ── الملفّ يحمل ما يملكه المستودع لا ما عُرض ──────────────
            // الشاشة تُحمّل ستّين صنفاً وتزيد بالتمرير، وكان التصدير
            // يكتب المحمَّل وحده في ملفٍّ عنوانه «أدويتي» بلا أن يقول
            // إنه ناقص. والبحث والفلترة تُحترمان: من فلتر بشركةٍ ثم
            // صدّر يريد تلك الشركة كاملةً لا المستودع كلّه.
            rowsLoader: () => ref
                .read(warehouseMedicineRepositoryProvider)
                .getAllMine(search: _query, company: _company),
          ),
          // زر الكتالوج العام: حدٌّ بلون العلامة — ثانوي لا رئيسي.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Material(
              color: Colors.transparent,
              shape: StadiumBorder(side: BorderSide(color: cs.primary)),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () async {
                  await context.push(TRoutes.whMedicineCatalog);
                  if (mounted) await _load(silent: true);
                },
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('الكتالوج العام',
                          style: context.text.bodySmall
                              ?.copyWith(color: cs.primary)),
                      const SizedBox(width: 6),
                      AppIcon(AppIcons.package, size: 15, color: cs.primary),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(onRefresh: _load, child: _buildBody()),
    );
  }

  Widget _buildBody() {
    final tk = context.tokens;
    final items = _visible();
    final gutter = context.pageGutter;

    // شريط أدواتٍ واحد: بحثٌ واستيرادٌ وتبديل عرضٍ في سطر على الشاشة
    // العريضة، وثلاثة أسطر على الضيّقة. كانت كلٌّ منها سطراً مستقلاً
    // يأكل ثُلث الشاشة قبل أن يظهر صنفٌ واحد.
    final wide = context.isDesktop;

    final search = AppSearchBar(
      hint: 'ابحث في أصناف المخزون…',
      onChanged: _onSearchChanged,
      onScanTap: _scanBarcode,
    );

    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ImportButton(onTap: () => context.push(TRoutes.whImportInventory)),
        const SizedBox(width: AppSpacing.sm),
        _ViewToggle(
          grid: _grid,
          onChanged: (v) => setState(() => _grid = v),
        ),
      ],
    );

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(gutter, AppSpacing.sm, gutter, 0),
          child: wide
              ? Row(
                  children: [
                    Expanded(child: search),
                    const SizedBox(width: AppSpacing.md),
                    actions,
                  ],
                )
              : Column(
                  children: [
                    search,
                    const SizedBox(height: AppSpacing.sm),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: actions,
                    ),
                  ],
                ),
        ),

        if (_companies.isNotEmpty)
          _CompanyFilterBar(
            companies: _companies,
            selected: _company,
            onPick: _pickCompany,
          ),

        Padding(
          padding: EdgeInsets.fromLTRB(
              gutter, AppSpacing.sm, gutter, AppSpacing.sm),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              _countLabel(items.length),
              style: context.text.bodySmall?.copyWith(color: tk.hint),
            ),
          ),
        ),

        Expanded(child: _buildList(items)),
      ],
    );
  }

  /// «٦٠ من ٤١٢ صنفاً» — ما حُمِّل وما يملك، لا خلط بينهما.
  String _countLabel(int shown) {
    if (_loading) return 'جارٍ التحميل…';

    final company = _company;
    if (_liveQuery.trim().isNotEmpty || _query.trim().isNotEmpty) {
      final scope = company == null ? '' : ' في «$company»';
      return shown < _total
          ? 'عُرض $shown من $_total نتيجة$scope'
          : '$shown نتيجة$scope';
    }

    if (company != null) {
      return shown < _total
          ? 'عُرض $shown من $_total صنفاً لـ«$company»'
          : '$shown ${shown == 1 ? 'صنف' : 'صنفاً'} لـ«$company»';
    }

    if (shown < _total) return 'عُرض $shown من $_total صنفاً في مستودعك';
    return '$shown ${shown == 1 ? 'دواء' : 'دواءً'} في مستودعك';
  }

  /// أعمدة تصدير «أدويتي».
  ///
  /// السعر الخام لا المصوغ في عمود Excel: صاحبه يُرتّب به ويجمعه،
  /// والنصّ المصوغ لا يُرتَّب إلا أبجدياً.
  static List<ExportColumn<WarehouseMedicine>> _medicineColumns() => [
        ExportColumn(
          header: 'الصنف',
          value: (m) => m.displayName,
          width: 34,
          pdfFlex: 5,
        ),
        ExportColumn(
          header: 'المادة الفعّالة',
          value: (m) => m.genericName,
          width: 26,
          pdfFlex: 4,
        ),
        ExportColumn(
          header: 'الشركة',
          value: (m) => m.manufacturerName,
          width: 20,
          pdfFlex: 3,
        ),
        ExportColumn(
          header: 'العيار',
          value: (m) => m.strength > 0 ? m.strength : '',
          text: (m) => m.strength > 0 ? formatQuantity(m.strength) : '—',
          width: 10,
        ),
        ExportColumn(
          header: 'الشكل',
          value: (m) => m.dosageForm.label,
          width: 12,
        ),
        ExportColumn(
          header: 'كود ساكو',
          value: (m) => m.sakoCode,
          width: 12,
        ),
        ExportColumn(
          header: 'السعر',
          value: (m) => m.effectivePrice ?? '',
          text: (m) => m.effectivePrice == null
              ? 'بلا سعر'
              : formatMoneyWith(m.effectivePrice!, m.currency),
          width: 14,
        ),
      ];

  // «مصدر السعر» (مشتقّ/يدوي) حُذف من التصدير بطلب صاحبه: تمييزٌ
  // داخليّ يخصّ المراجعة، والملفّ يُرسَل إلى صيدليةٍ لا تعنيها طريقةُ
  // اشتقاق الرقم. وهو ظاهرٌ في الشاشة كما كان.

  Widget _buildList(List<WarehouseMedicine> items) {
    if (_loading) return const AppListSkeleton(variant: SkeletonVariant.row);
    if (_error != null) return ErrorState.of(_error!, onRetry: _load);

    if (items.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: AppSpacing.x3l),
          EmptyState(
            icon: Icons.medication_outlined,
            message: _liveQuery.trim().isNotEmpty || _query.trim().isNotEmpty
                ? (_company == null
                    ? 'لا دواء يطابق بحثك في أدويتك'
                    : 'لا دواء يطابق بحثك ضمن «$_company» — '
                        'جرّب إزالة فلترة الشركة')
                : _company != null
                    ? 'لا أصناف لـ«$_company» في مستودعك'
                    : 'لا أدوية بعد — أضفها من «الكتالوج العام» '
                        'لتبني عليها عروضك',
          ),
        ],
      );
    }

    final tk = context.tokens;
    final gutter = context.pageGutter;
    final hasMore = items.length < _total;

    // ── ذيلُ التحميل — لا زرَّ يُضغَط ───────────────────────────────
    // كان زرّاً بعرض ثلاثمئة وعشرين يقول «عرض ٦٠ صنفاً إضافياً»،
    // يُضغَط ستّ مرّات لبلوغ أربعمئة صنف. والتمريرُ يجلب أصلاً قبل
    // بلوغ النهاية بمسافة شاشة، فالزرُّ كان يُرى ويُضغَط بلا داعٍ.
    //
    // وما بقي سطرٌ يقول إن الجلب جارٍ. ويبقى معه مخرجٌ يدوي لحالةٍ
    // واحدة: جلبٌ أخفق فتوقّف التمرير عن المحاولة — وعندها لا يُقال
    // «عرض المزيد» بل «أعد المحاولة»، فالفرقُ بينهما ما حدث.
    final footer = hasMore
        ? Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: Center(
              child: _loadingMore
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          'يُحمِّل… (${_remaining()} باقٍ)',
                          style: context.text.bodySmall
                              ?.copyWith(color: tk.hint),
                        ),
                      ],
                    )
                  : TextButton(
                      onPressed: _loadMore,
                      child: Text(
                        _loadMoreFailed
                            ? 'تعذّر الجلب — أعد المحاولة'
                            : 'تحميل الباقي (${_remaining()})',
                        style: context.text.bodySmall?.copyWith(
                          color: _loadMoreFailed
                              ? tk.danger
                              : context.colors.primary,
                        ),
                      ),
                    ),
            ),
          )
        : const SizedBox.shrink();

    // وضعان: شبكةُ بطاقاتٍ بصرية، وجدولٌ يُفرَز ويُمسَح بالعين.
    // المفتاح موجودٌ في شريط الأدوات أصلاً، وهذا ما صار يُبدّله.
    if (_grid) {
      return BoardContent(
        child: LayoutBuilder(
          builder: (context, box) {
            // الشبكة تُحسب من العرض المتاح داخل اللوح لا من عرض النافذة:
            // الشريط الجانبي والهوامش تأكل مئتي بكسل، وحسابُها من النافذة
            // يُعطي عموداً زائداً فتُضغط البطاقات.
            final cols =
                columnsFor(box.maxWidth - gutter * 2, minTile: 340, max: 5);

            return ListView(
              controller: _scroll,
              padding: EdgeInsets.fromLTRB(gutter, 0, gutter, AppSpacing.x3l),
              children: [
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    mainAxisSpacing: AppSpacing.md,
                    crossAxisSpacing: AppSpacing.md,
                    // ارتفاعٌ ثابت لا نسبة: محتوى البطاقة معروف (اسمٌ
                    // وسطران وسعرٌ وإجراءان)، والنسبة تُطيلها كلّما اتّسعت
                    // الشاشة فتصير مستطيلاتٍ فارغة.
                    mainAxisExtent: 150,
                  ),
                  itemCount: items.length,
                  itemBuilder: (_, i) => _MedicineCard(
                    medicine: items[i],
                    onRemove: () => _remove(items[i]),
                    onEditPrice: () => _editPrice(items[i]),
                  ),
                ),
                footer,
              ],
            );
          },
        ),
      );
    }

    return BoardContent(
      child: Padding(
        padding: EdgeInsets.fromLTRB(gutter, 0, gutter, AppSpacing.lg),
        child: AppDataTable<WarehouseMedicine>(
          rows: items,
          rowId: (m) => m.id,
          // خانةُ الصنف سطران: الاسمُ التجاري والمادةُ الفعّالة.
          rowHeight: 46,
          scrollController: _scroll,
          columns: _tableColumns(),
          onActivate: _editPrice,
          contextMenuItems: (m) => [
            AppMenuItem(
              label: m.price == null ? 'حدّد سعراً' : 'تعديل السعر',
              icon: AppIcons.pencil,
              onTap: () => _editPrice(m),
            ),
            const AppMenuItem.separator(),
            AppMenuItem(
              label: 'إزالة من أدويتي',
              icon: AppIcons.x,
              danger: true,
              onTap: () => _remove(m),
            ),
          ],
          bulkActionsBuilder: (selected, clear) => AppTableBulkBar(
            count: selected.length,
            onClear: clear,
            actions: [
              AppToolbarButton(
                label: 'إزالة المحدَّد',
                icon: AppIcons.x,
                danger: true,
                onPressed: () => _removeMany(selected, clear),
              ),
            ],
          ),
          // تحت عرض الكسر — أو على الهاتف — يعود صفوفاً مضغوطة.
          cardBuilder: (_, m) => _MedicineCard(
            medicine: m,
            dense: true,
            onRemove: () => _remove(m),
            onEditPrice: () => _editPrice(m),
          ),
          footer: footer,
        ),
      ),
    );
  }

  /// أعمدةُ جدول «أدويتي».
  ///
  /// الفرزُ على القيمة الخام لا على النصّ المصوغ: السعرُ المصوغ يُرتَّب
  /// أبجدياً فيأتي الألفُ قبل التسعمئة.
  List<AppTableColumn<WarehouseMedicine>> _tableColumns() {
    final tk = context.tokens;
    return [
      AppTableColumn<WarehouseMedicine>(
        header: 'الصنف',
        flex: 4,
        sortBy: (m) => m.displayName,
        cell: (ctx, m) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(m.displayName, maxLines: 1, overflow: TextOverflow.ellipsis),
            if (m.genericName.isNotEmpty)
              Text(m.genericName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ctx.text.labelSmall?.copyWith(color: tk.hint)),
          ],
        ),
      ),
      AppTableColumn<WarehouseMedicine>(
        header: 'الشركة',
        flex: 2,
        sortBy: (m) => m.manufacturerName,
        cell: (_, m) => Text(m.manufacturerName,
            maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      AppTableColumn<WarehouseMedicine>(
        header: 'الشكل',
        width: 96,
        sortBy: (m) => m.dosageForm.label,
        cell: (_, m) => Text(m.dosageForm.label,
            maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      AppTableColumn<WarehouseMedicine>(
        header: 'كود ساكو',
        width: 104,
        sortBy: (m) => m.sakoCode,
        cell: (ctx, m) => Text(
          m.sakoCode.isEmpty ? '—' : m.sakoCode,
          style: ctx.text.labelSmall?.copyWith(color: tk.hint),
        ),
      ),
      AppTableColumn<WarehouseMedicine>(
        header: 'السعر',
        flex: 2,
        numeric: true,
        sortBy: (m) => m.effectivePrice,
        cell: (ctx, m) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (m.effectivePrice != null)
              Text(formatMoneyWith(m.effectivePrice!, m.currency), maxLines: 1)
            else if (m.needsManualPrice)
              Text('سعّره بنفسك',
                  style: ctx.text.labelSmall?.copyWith(color: tk.warning))
            else
              Text('لا سعر ولا نشرة',
                  style: ctx.text.labelSmall?.copyWith(color: tk.hint)),
            if (m.isDerivedPrice)
              Text('تقديري',
                  style: ctx.text.labelSmall?.copyWith(color: tk.hint)),
          ],
        ),
      ),
    ];
  }

  /// إزالةُ ما حُدِّد دفعةً — بتأكيدٍ واحدٍ يقول العدد.
  Future<void> _removeMany(
    List<WarehouseMedicine> selected,
    VoidCallback clear,
  ) async {
    if (selected.isEmpty) return;
    final n = selected.length;
    final ok = await AppDialog.confirm(
      context,
      title: 'إزالة من أدويتي',
      message: n == 1
          ? 'سيُزال «${selected.first.displayName}» من قائمة أدويتك.'
          : 'سيُزال $n أصناف من قائمة أدويتك. لا يؤثر ذلك في العروض '
              'المنشورة التي تضمّها.',
      confirmLabel: 'إزالة',
      cancelLabel: 'تراجع',
      danger: true,
    );
    if (!ok || !mounted) return;

    final repo = ref.read(warehouseMedicineRepositoryProvider);
    var failed = 0;
    for (final m in selected) {
      try {
        await repo.remove(m.id);
      } catch (_) {
        failed++;
      }
    }
    if (!mounted) return;
    clear();
    await _load(silent: true);
    if (!mounted) return;
    if (failed == 0) {
      AppToast.success(context, 'أُزيل $n ${n == 1 ? 'صنف' : 'أصناف'}');
    } else {
      AppToast.warning(context, 'تعذّرت إزالة $failed من $n');
    }
  }

  int _remaining() {
    final shown = _items?.length ?? 0;
    final left = _total - shown;
    return left < _pageSize ? left : _pageSize;
  }
}

/// نتيجة حوار السعر — تميّز «أُلغي الحوار» (null) عن «سُحب السعر» (قيمة
/// بداخلها null)، وهما قراران مختلفان لا يصحّ خلطهما.
class _PriceResult {
  const _PriceResult(this.value);
  final double? value;
}

class _MedicineCard extends StatelessWidget {
  const _MedicineCard({
    required this.medicine,
    required this.onRemove,
    required this.onEditPrice,
    this.dense = false,
  });

  final WarehouseMedicine medicine;
  final VoidCallback onRemove;
  final VoidCallback onEditPrice;

  /// صفٌّ منخفض لعرض القائمة — الوصف سطرٌ واحد والهوامش أضيق.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final tk = context.tokens;
    final m = medicine;

    final spec = [
      if (m.genericName.isNotEmpty) m.genericName,
      m.dosageForm.label,
      if (m.manufacturerName.isNotEmpty) m.manufacturerName,
    ].join(' · ');

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(m.displayName,
                        style: context.text.titleSmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 3),
                    Text(spec,
                        style:
                            context.text.bodySmall?.copyWith(color: tk.hint),
                        maxLines: dense ? 1 : 2,
                        overflow: TextOverflow.ellipsis),
                    // الصنف الحرّ لا كود ساكو له — وسطرٌ فارغ مكانه
                    // يُوحي ببيانٍ ناقص، فيُستبدل بوسمٍ يقول ما هو.
                    if (m.sakoCode.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text('كود ساكو: ${m.sakoCode}',
                          style: context.text.labelSmall
                              ?.copyWith(color: tk.hint)),
                    ] else if (m.isCatalogFree && !dense) ...[
                      const SizedBox(height: AppSpacing.xs),
                      const StatusBadge(
                          label: 'صنف خاص بك', tone: StatusTone.neutral),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // السعر أولاً: هو ما تراه الصيدليات. وحين لا يُدخله
                  // المستودع يدوياً يُشتقّ من سعر المستهلك (٧٤٪) — فلا
                  // يظنّ صنفه بلا سعر بينما يُباع فعلاً بسعر مشتقّ.
                  if (m.effectivePrice != null)
                    Text(
                      formatMoneyWith(m.effectivePrice!, m.currency),
                      style: context.priceStyle,
                    )
                  // سببان مختلفان لغياب السعر وعلاجهما مختلف: اختلافُ
                  // العملة يحلّه المستودع بإدخال سعر، وغيابُ سعر المستهلك
                  // لا حيلة فيه.
                  else if (m.needsManualPrice)
                    Text(
                      'سعّره بنفسك',
                      style: context.text.labelSmall
                          ?.copyWith(color: tk.warning),
                    )
                  else
                    Text(
                      'لا سعر ولا نشرة',
                      style: context.text.labelSmall?.copyWith(color: tk.hint),
                    ),
                  if (m.isDerivedPrice)
                    Text(
                      'تقديري (٧٤٪ من سعر المستهلك)',
                      style: context.text.labelSmall?.copyWith(color: tk.hint),
                    ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton(
                        onPressed: onEditPrice,
                        style: _denseButton,
                        child: Text(
                          m.price == null ? 'حدّد سعراً' : 'تعديل',
                          style:
                              context.text.bodySmall?.copyWith(color: cs.primary),
                        ),
                      ),
                      TextButton(
                        onPressed: onRemove,
                        style: _denseButton,
                        child: Text(
                          'إزالة',
                          style:
                              context.text.bodySmall?.copyWith(color: cs.error),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  // إجراءان متجاوران داخل بطاقة — الحشوة الافتراضية تجعلهما يزاحمان النص.
  static final ButtonStyle _denseButton = TextButton.styleFrom(
    padding: const EdgeInsets.symmetric(horizontal: 6),
    minimumSize: Size.zero,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );
}

/// زرّ الاستيراد — زرٌّ لا شريحةٌ ممتدّة بعرض الشاشة.
///
/// كان شريطاً يمتدّ بعرض المكتب كلّه لجملةٍ من أربع كلمات، وهو الشكل
/// الذي يجعل الشاشة تبدو هاتفاً مكبَّراً: عنصرٌ بُني لعرض ٣٦٠ بكسل
/// مشدودٌ إلى ١٧٠٠.
/// شريطُ فلترةٍ بالشركة — شرائح أفقية فوق القائمة.
///
/// ── لماذا شرائحُ لا قائمةٌ منسدلة؟ ─────────────────────────────────────
/// لأنّ الشركات المهمّة قليلة: مستودعٌ بأربعمئة صنفٍ يشتريها من عشرين
/// شركة، وأربعٌ منها تحمل نصف القائمة. والشرائح تُظهر الأربع وعدد كلٍّ
/// منها بلا نقرة، فيُرى التوزيع قبل أن يُفلتَر.
///
/// والعدد على الشريحة من المستودع كلّه لا من المحمَّل: «تاميكو ٨٧» تعني
/// سبعةً وثمانين في مستودعك، لا سبعةً وثمانين مما حُمِّل الآن.
class _CompanyFilterBar extends StatelessWidget {
  const _CompanyFilterBar({
    required this.companies,
    required this.selected,
    required this.onPick,
  });

  final List<MedicineCompany> companies;
  final String? selected;
  final ValueChanged<String?> onPick;

  @override
  Widget build(BuildContext context) {
    final gutter = context.pageGutter;

    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: gutter),
        children: [
          // «الكلّ» أوّلاً وهي طريق الرجوع: من فلتر ثم أراد المستودع
          // كلّه يجدها حيث بدأ، لا في آخر عشرين شريحة.
          AppFilterChip(
            label: 'كل الشركات',
            selected: selected == null,
            onTap: () => onPick(null),
          ),
          for (final c in companies) ...[
            const SizedBox(width: AppSpacing.sm),
            AppFilterChip(
              label: '${c.name} · ${c.count}',
              selected: selected == c.name,
              onTap: () => onPick(c.name),
            ),
          ],
        ],
      ),
    );
  }
}

class _ImportButton extends StatelessWidget {
  const _ImportButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final tk = context.tokens;

    return Tooltip(
      message: 'استيراد المخزون من ملف Excel',
      child: Material(
        color: tk.brandSurface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg, vertical: 13),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(AppIcons.fileImport, size: 18, color: cs.primary),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'استيراد مخزون',
                  style: context.text.labelMedium?.copyWith(color: cs.primary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// مبدّل شبكة/قائمة — زوجُ أيقوناتٍ بطراز سطح المكتب.
class _ViewToggle extends StatelessWidget {
  const _ViewToggle({required this.grid, required this.onChanged});

  final bool grid;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final tk = context.tokens;

    Widget seg(AppIcons icon, bool active, String tip, VoidCallback onTap) =>
        Tooltip(
          message: tip,
          child: InkWell(
            onTap: active ? null : onTap,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md, vertical: 11),
              decoration: BoxDecoration(
                color: active ? cs.surface : Colors.transparent,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                boxShadow: active ? tk.cardShadow : null,
              ),
              child: AppIcon(icon,
                  size: 18, color: active ? cs.primary : tk.hint),
            ),
          ),
        );

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: tk.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          seg(AppIcons.layoutGrid, grid, 'عرض شبكي', () => onChanged(true)),
          seg(AppIcons.listRows, !grid, 'عرض قائمة', () => onChanged(false)),
        ],
      ),
    );
  }
}

