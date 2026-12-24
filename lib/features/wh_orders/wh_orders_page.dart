import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tawrid_app/app/router/routes.dart';
import 'package:tawrid_app/app/theme/app_spacing.dart';
import 'package:tawrid_app/app/theme/app_tokens_ext.dart';
import 'package:tawrid_app/core/network/api_exception.dart';
import 'package:tawrid_app/features/wh_home/wh_home_page.dart' show WhOrderCard;
import 'package:tawrid_app/features/wh_orders/wh_order_detail_page.dart';
import 'package:tawrid_app/models/enums.dart';
import 'package:tawrid_app/models/supply_order_models.dart';
import 'package:tawrid_app/repositories/supply_order_repository.dart';
import 'package:tawrid_app/repositories/warehouse_profile_repository.dart';
import 'package:tawrid_app/shared/ui/ui.dart';
import 'package:tawrid_app/shared/widgets/app_states.dart';
import 'package:tawrid_app/shared/utils/export.dart';
import 'package:tawrid_app/shared/utils/money.dart';

/// نغمة شارة حالة الطلبية عند المستودع — مشتركة مع الرئيسية والتفاصيل.
StatusTone whOrderTone(SupplyOrderStatus s) => switch (s) {
      SupplyOrderStatus.pending => StatusTone.warning,
      SupplyOrderStatus.confirmed => StatusTone.brand,
      SupplyOrderStatus.processing => StatusTone.brand,
      SupplyOrderStatus.shipped => StatusTone.info,
      SupplyOrderStatus.delivered => StatusTone.info,
      SupplyOrderStatus.completed => StatusTone.success,
      SupplyOrderStatus.cancelled => StatusTone.danger,
    };

/// رتبةُ الحالة في الخدمة — الأصغرُ أحوجُ إلى عمل.
///
/// بها تُرتَّب القائمة افتراضياً، فيظهر ما ينتظر قراراً فوق ما يسير
/// في طريقه فوق ما انتهى. والطلبُ الذي لم يُؤكَّد بعدُ أولى بالنظر من
/// طلبٍ شُحن أمس.
///
/// وهي رتبةُ عملٍ لا رتبةُ عرض: الملغاةُ في آخرها لا لأنها الأحدث
/// حالاً بل لأنه لا عملَ فيها.
int _serviceRank(SupplyOrderStatus s) => switch (s) {
      SupplyOrderStatus.pending => 0,
      SupplyOrderStatus.confirmed => 1,
      SupplyOrderStatus.processing => 2,
      SupplyOrderStatus.shipped => 3,
      SupplyOrderStatus.delivered => 4,
      SupplyOrderStatus.completed => 5,
      SupplyOrderStatus.cancelled => 6,
    };

// تبويبات الطلبات الواردة: الكل، الجديدة، المؤكدة، قيد التجهيز، المكتملة.
//
// «الكل» هو الافتراضي ولا يُخفي إلا المكتملة: المستودعُ يفتح الشاشة
// ليرى ما عليه، وما عليه موزَّعٌ على أربع حالات. وكان الافتراضي
// «الجديدة» وحدها، فطلبٌ أُكّد أمس ولم يُجهَّز اليومَ لا يراه أحدٌ
// حتى يُنقَر تبويبُه.
//
// والمكتملةُ وحدها تُخفى — لا الملغاة ولا المسلَّمة: الإلغاءُ خبرٌ
// يُرى، والتسليمُ ينتظر إغلاقاً. أمّا المكتملةُ فلا يبقى فيها شيء.
//
// «المكتملة» (التبويب) تضم كل ما خرج من دورة العمل — مشحونة ومسلَّمة
// ومكتملة وملغاة: بعدها لا يبقى على المستودع إجراء، والتفريق بينها
// يخصّ السجلّ لا القائمة.
enum _WhOrdersTab {
  all('الكل'),
  isNew('الجديدة'),
  confirmed('المؤكدة'),
  processing('قيد التجهيز'),
  done('المكتملة');

  const _WhOrdersTab(this.label);
  final String label;

  bool matches(SupplyOrderStatus s) => switch (this) {
        _WhOrdersTab.all => s != SupplyOrderStatus.completed,
        _WhOrdersTab.isNew => s == SupplyOrderStatus.pending,
        _WhOrdersTab.confirmed => s == SupplyOrderStatus.confirmed,
        _WhOrdersTab.processing => s == SupplyOrderStatus.processing,
        _WhOrdersTab.done => s == SupplyOrderStatus.shipped ||
            s == SupplyOrderStatus.delivered ||
            s == SupplyOrderStatus.completed ||
            s == SupplyOrderStatus.cancelled,
      };

  String countLabel(int n) => switch (this) {
        _WhOrdersTab.all =>
          '$n ${n == 1 ? 'طلب' : 'طلبات'} · المكتملةُ مخفيّة',
        _WhOrdersTab.isNew =>
          '$n ${n == 1 ? 'طلب جديد' : 'طلبات جديدة'} بانتظار قرارك',
        _WhOrdersTab.confirmed => '$n ${n == 1 ? 'طلب مؤكَّد' : 'طلبات مؤكَّدة'}',
        _WhOrdersTab.processing => '$n ${n == 1 ? 'طلب' : 'طلبات'} قيد التجهيز',
        _WhOrdersTab.done => '$n ${n == 1 ? 'طلب منتهٍ' : 'طلبات منتهية'}',
      };

  String get emptyMessage => switch (this) {
        _WhOrdersTab.all => 'لا طلبات — ما عدا المكتملة',
        _WhOrdersTab.isNew => 'لا طلبات جديدة بانتظار قرارك',
        _WhOrdersTab.confirmed => 'لا طلبات مؤكَّدة حالياً',
        _WhOrdersTab.processing => 'لا طلبات قيد التجهيز',
        _WhOrdersTab.done => 'لا طلبات منتهية بعد',
      };
}

// الطلبات الواردة للمستودع (Figma: المستودع / الطلبات).
class WhOrdersPage extends ConsumerStatefulWidget {
  const WhOrdersPage({super.key});

  @override
  ConsumerState<WhOrdersPage> createState() => _WhOrdersPageState();
}

class _WhOrdersPageState extends ConsumerState<WhOrdersPage> {
  List<SupplyOrderSummary>? _orders;
  bool _loading = true;
  ApiException? _error;
  _WhOrdersTab _tab = _WhOrdersTab.all;

  /// الطلبُ المعروض في لوح التفاصيل — معرّفُه لا نسخته: القائمة تُعاد
  /// جلبَها فتتبدّل الكائنات، والمعرّف يبقى.
  String? _selectedId;

  final _searchFocus = FocusNode(debugLabel: 'ordersSearch');

  @override
  void dispose() {
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// [silent] يُحدّث بلا مؤشّر تحميل — عند العودة من التفاصيل.
  Future<void> _load({bool silent = false}) async {
    setState(() {
      if (!silent) _loading = true;
      _error = null;
    });
    try {
      final list = await ref
          .read(supplyOrderRepositoryProvider)
          .getWarehouseOrders(limit: 50);
      if (!mounted) return;
      setState(() {
        _orders = list;
        _loading = false;
      });
      // شريطُ الحالة يقول كم طلباً حُمِّل ومتى — بلا أن تعرف الشاشةُ
      // أين يُرسَم ذلك.
      ref.read(appStatusProvider.notifier).synced(
            countLabel: '${list.length} ${list.length == 1 ? 'طلب' : 'طلباً'}',
          );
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
        crumbs: const [Crumb('الطلبات الواردة')],
        showRefresh: true,
        onRefresh: _loading ? null : _load,
        actions: [
          ExportButton<SupplyOrderSummary>(
            compact: true,
            fileName: 'الطلبيات-الواردة',
            title: 'الطلبيات الواردة',
            issuer: ref.watch(warehouseMeProvider).value?.warehouseName,
            sheetName: 'الطلبيات',
            facts: [
              (label: 'عدد الطلبيات', value: '${(_orders ?? const []).length}'),
            ],
            columns: _orderColumns(),
            rows: _orders ?? const [],
          ),
        ],
      ),
      body: AppScreenIntents(
        onRefresh: _loading ? null : _load,
        searchFocusNode: _searchFocus,
        onDismiss: _selectedId == null
            ? null
            : () => setState(() => _selectedId = null),
        child: _buildBody(),
      ),
    );
  }

  /// أعمدة تصدير الطلبيات الواردة.
  static List<ExportColumn<SupplyOrderSummary>> _orderColumns() => [
        ExportColumn(
          header: 'رقم الطلبية',
          value: (o) => o.orderNumber,
          width: 16,
          pdfFlex: 3,
        ),
        ExportColumn(
          header: 'الصيدلية',
          value: (o) => o.pharmacyName ?? '',
          width: 26,
          pdfFlex: 4,
        ),
        ExportColumn(
          header: 'المدينة',
          value: (o) => o.pharmacyCity ?? '',
          width: 14,
        ),
        ExportColumn(
          header: 'الحالة',
          value: (o) => o.status.label,
          width: 14,
        ),
        ExportColumn(
          header: 'الأصناف',
          value: (o) => o.itemCount,
          width: 9,
        ),
        ExportColumn(
          header: 'الإجمالي',
          value: (o) => o.totalAmount ?? '',
          text: (o) => o.totalAmount == null
              ? '—'
              : formatMoneyWith(o.totalAmount!, o.currency),
          width: 15,
        ),
        ExportColumn(
          header: 'تاريخ الطلب',
          value: (o) => _day(o.createdOn),
          width: 13,
        ),
        ExportColumn(
          header: 'التسليم المتوقّع',
          value: (o) =>
              o.expectedDeliveryDate == null ? '—' : _day(o.expectedDeliveryDate!),
          width: 14,
        ),
      ];

  /// تاريخٌ قصير للتصدير — لا «منذ ساعة»: الملف يُقرأ بعد شهر.
  static String _day(DateTime d) {
    final l = d.toLocal();
    return '${l.year}/${l.month.toString().padLeft(2, '0')}/'
        '${l.day.toString().padLeft(2, '0')}';
  }

  Future<void> _openDetails(SupplyOrderSummary order) async {
    await context.push(TRoutes.whOrderDetail(order.id));
    if (mounted) await _load(silent: true);
  }

  /// أعمدةُ جدول الطلبات.
  ///
  /// الفرزُ على القيمة الخام: التاريخُ المصوغ والمبلغُ المصوغ يُرتَّبان
  /// أبجدياً فيسبق «٩٠٠» رقمَ «١٬٢٠٠».
  List<AppTableColumn<SupplyOrderSummary>> _tableColumns() {
    final tk = context.tokens;
    return [
      AppTableColumn<SupplyOrderSummary>(
        header: 'رقم الطلبية',
        width: 118,
        sortBy: (o) => o.orderNumber,
        cell: (_, o) =>
            Text(o.orderNumber, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      AppTableColumn<SupplyOrderSummary>(
        header: 'الصيدلية',
        flex: 3,
        sortBy: (o) => o.pharmacyName ?? '',
        cell: (ctx, o) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(o.pharmacyName ?? 'صيدلية',
                maxLines: 1, overflow: TextOverflow.ellipsis),
            if ((o.pharmacyCity ?? '').isNotEmpty)
              Text(o.pharmacyCity!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ctx.text.labelSmall?.copyWith(color: tk.hint)),
          ],
        ),
      ),
      AppTableColumn<SupplyOrderSummary>(
        header: 'الأصناف',
        width: 96,
        numeric: true,
        sortBy: (o) => o.itemCount,
        cell: (_, o) => Text('${o.itemCount}'),
      ),
      AppTableColumn<SupplyOrderSummary>(
        header: 'الإجمالي',
        flex: 2,
        numeric: true,
        sortBy: (o) => o.totalAmount,
        cell: (ctx, o) => o.totalAmount == null
            ? Text('—', style: ctx.text.labelSmall?.copyWith(color: tk.hint))
            : Text(formatMoneyWith(o.totalAmount!, o.currency), maxLines: 1),
      ),
      AppTableColumn<SupplyOrderSummary>(
        header: 'وصل',
        width: 104,
        sortBy: (o) => o.createdOn,
        cell: (ctx, o) => Text(
          _day(o.createdOn),
          style: ctx.text.labelSmall?.copyWith(color: tk.hint),
        ),
      ),
      AppTableColumn<SupplyOrderSummary>(
        header: 'الحالة',
        width: 108,
        sortBy: (o) => o.status.label,
        cell: (_, o) =>
            StatusBadge(label: o.status.label, tone: whOrderTone(o.status)),
      ),
    ];
  }

  Widget _buildBody() {
    if (_loading) return const AppListSkeleton();
    if (_error != null) return ErrorState.of(_error!, onRetry: _load);

    final all = _orders ?? const <SupplyOrderSummary>[];
    // ترتيبٌ افتراضيّ لا مفروض: جدولُ البيانات يعرض الصفوفَ كما
    // تُعطى ما لم يُنقَر رأسُ عمود، فهذا ترتيبُ البداية وللمستخدم
    // أن يُبدّله بنقرة.
    final shown = all.where((o) => _tab.matches(o.status)).toList()
      ..sort((a, b) {
        final rank = _serviceRank(a.status).compareTo(_serviceRank(b.status));
        if (rank != 0) return rank;
        // داخل الحالة الواحدة: الأحدثُ أوّلاً.
        return b.createdOn.compareTo(a.createdOn);
      });

    // المحدَّد يُطابَق بالمعرّف داخل المعروض: تبديلُ التبويب قد يُخرجه
    // من القائمة، ولوحُ تفاصيلٍ لصفٍّ لا تراه يُربك.
    final selected = shown.where((o) => o.id == _selectedId).firstOrNull;

    return BoardContent(
      child: LayoutBuilder(builder: (context, box) {
      final split = AppSplitView.splitsAt(box.maxWidth, breakpoint: _splitAt);

      final master = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _tabsRow(),
          Expanded(child: _table(shown, split: split)),
        ],
      );

      return AppSplitView(
        storageKey: 'whOrders',
        // جدولُ الطلبات ستّةُ أعمدة: تحت هذا العرض يرتدّ بطاقاتٍ،
        // فالتقسيمُ يُؤجَّل حتى يتّسع المكان للجدول واللوح معاً.
        breakpoint: _splitAt,
        // القائمةُ أوسعُ من النصف: جدولُ الطلبات ستّةُ أعمدة، ولوحٌ
        // بنسبة ٠٫٤٢ يُنزله تحت حدّه الأدنى فيرتدّ بطاقاتٍ — وتضيع
        // الفائدةُ التي من أجلها صار جدولاً.
        initialMasterFraction: 0.56,
        master: master,
        detail: selected == null
            ? null
            : WhOrderDetailPage(
                // المفتاحُ يُعيد بناء اللوح عند تبديل الصفّ — بدونه
                // تبقى الحالةُ القديمة ويُعرض طلبٌ بمحتوى آخر.
                key: ValueKey(selected.id),
                orderId: selected.id,
                embedded: true,
                onChanged: () => _load(silent: true),
              ),
        placeholder: const AppSplitPlaceholder(
          message: 'اختر طلباً لعرض تفاصيله',
        ),
      );
      }),
    );
  }

  Widget _tabsRow() {
    final tk = context.tokens;
    final all = _orders ?? const <SupplyOrderSummary>[];

    return Padding(
      padding: EdgeInsets.fromLTRB(
          context.pageGutter, AppSpacing.md, context.pageGutter, AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // صفٌّ ملتفّ لا ممرَّر: على سطح المكتب تتّسع الأربعُ شرائح
          // لسطرٍ واحد، والتمريرُ الأفقي يُخفي ما لا داعي لإخفائه.
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final t in _WhOrdersTab.values)
                AppFilterChip(
                  label: t.label,
                  selected: _tab == t,
                  onTap: () => setState(() => _tab = t),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            _tab.countLabel(all.where((o) => _tab.matches(o.status)).length),
            style: context.text.bodySmall?.copyWith(color: tk.hint),
          ),
        ],
      ),
    );
  }

  /// عتبةُ تقسيم الطلبات — جدولٌ بستّة أعمدة يحتاج أكثر من الحدّ الأدنى.
  static const _splitAt = 1100.0;

  Widget _table(List<SupplyOrderSummary> shown, {required bool split}) {
    return AppDataTable<SupplyOrderSummary>(
      rows: shown,
      rowId: (o) => o.id,
      columns: _tableColumns(),
      // خانةُ الصيدلية سطران (الاسمُ والمدينة)، فلا يكفيها ارتفاعُ
      // الصفّ الافتراضيّ المقدَّر لسطرٍ واحد.
      rowHeight: 46,
      minTableWidth: 560,
      emptyState: ListView(
        children: [
          const SizedBox(height: AppSpacing.x3l),
          EmptyState(icon: Icons.inbox_outlined, message: _tab.emptyMessage),
        ],
      ),
      // يُفتح في اللوح المجاور متى كان قائماً؛ وإلّا تُدفَع الشاشة
      // كاملة. والقرارُ من العرض الذي يُقسَّم لا من عرض النافذة.
      onActivate: (o) {
        if (split) {
          setState(() => _selectedId = o.id);
        } else {
          _openDetails(o);
        }
      },
      contextMenuItems: (o) => [
        AppMenuItem(
          label: 'فتح التفاصيل',
          icon: AppIcons.eye,
          onTap: () => setState(() => _selectedId = o.id),
        ),
        AppMenuItem(
          label: 'فتح في شاشة كاملة',
          icon: AppIcons.chevronBackRtl,
          onTap: () => _openDetails(o),
        ),
      ],
      cardBuilder: (_, o) => WhOrderCard(
        order: o,
        onTap: () => _openDetails(o),
      ),
      footer: null,
    );
  }

}
