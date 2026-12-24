import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:tawrid_app/app/theme/app_spacing.dart';
import 'package:tawrid_app/app/theme/app_tokens_ext.dart';
import 'package:tawrid_app/core/network/api_exception.dart';
import 'package:tawrid_app/models/enums.dart';
import 'package:tawrid_app/models/supply_order_models.dart';
import 'package:tawrid_app/repositories/conversation_repository.dart';
import 'package:tawrid_app/repositories/supply_order_repository.dart';
import 'package:tawrid_app/shared/ui/ui.dart';
import 'package:tawrid_app/shared/utils/export.dart';
import 'package:tawrid_app/shared/utils/money.dart';
import 'package:tawrid_app/shared/utils/relative_time.dart';
import 'package:tawrid_app/shared/widgets/app_states.dart';
import 'wh_orders_page.dart' show whOrderTone;
import 'package:tawrid_app/features/conversations/conversation_chat_page.dart';

// تفاصيل الطلب الوارد عند المستودع (Figma: المستودع / تفاصيل الطلب).
//
// شاشة قرار: من طلب، وماذا طلب بالضبط، وكم قيمته — ثم قبول أو رفض.
// الإجراءات تتبع ما يسمح به الخادم من انتقالات الحالة، لا أكثر.
class WhOrderDetailPage extends ConsumerStatefulWidget {
  const WhOrderDetailPage({
    required this.orderId,
    this.embedded = false,
    this.onChanged,
    super.key,
  });

  final String orderId;

  /// مرسومةٌ داخل لوح التفاصيل لا كشاشةٍ مدفوعة.
  ///
  /// الفرقُ في الهيكل لا في المحتوى: المُضمَّنة بلا `Scaffold` ولا
  /// مسارِ تنقّلٍ يعود — القائمةُ بجانبها هي «أين أنت».
  final bool embedded;

  /// تُنادى بعد كل تغييرٍ يمسّ القائمة — فتُحدّث نفسها بلا رجوع.
  final VoidCallback? onChanged;

  @override
  ConsumerState<WhOrderDetailPage> createState() => _WhOrderDetailPageState();
}

class _WhOrderDetailPageState extends ConsumerState<WhOrderDetailPage> {
  SupplyOrderDetail? _order;
  List<StatusHistoryItem> _history = const [];
  bool _loading = true;
  bool _busy = false;
  ApiException? _error;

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
      final repo = ref.read(supplyOrderRepositoryProvider);
      final order = await repo.getWarehouseOrderById(widget.orderId);
      List<StatusHistoryItem> history;
      try {
        history = await repo.getWarehouseOrderHistory(widget.orderId);
      } catch (_) {
        // السجلّ تفصيل مساعد: فشله لا يمنع عرض الطلب واتخاذ القرار.
        history = const [];
      }
      if (!mounted) return;
      setState(() {
        _order = order;
        _history = history;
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

  double get _itemsTotal {
    final items = _order?.items ?? const <SupplyOrderItem>[];
    return items.fold<double>(
        0, (sum, i) => sum + (i.agreedUnitPrice ?? 0) * i.quantity);
  }

  /// عملة أسعار هذه الطلبية — مجمَّدة فيها، لا ثابتَ منصّة.
  String get _currency => _order?.currency ?? 'SYP';

  /// الكمية المجانية: يحسبها الخادم من الشرائح المركَّبة ويُجمّدها
  /// (freeQuantity)؛ والنسبة القديمة احتياطٌ لطلبيات سبقت الشرائح.
  /// هذا ما يُحضِّره المستودع فعلاً مع الطلبية.
  double get _freeUnits {
    final items = _order?.items ?? const <SupplyOrderItem>[];
    return items.fold<double>(0, (sum, i) => sum + _freeOf(i));
  }

  /// بونصُ صنفٍ واحد — بالقاعدة نفسها التي يجمع بها [_freeUnits].
  ///
  /// كان المجموعُ يحسبها والصفُّ يحسبها بطريقةٍ أخرى (النسبةَ وحدها)،
  /// فيختلف ما في السطر عمّا في الإجمالي لطلبيةٍ جُمّد بونصُها.
  static double _freeOf(SupplyOrderItem i) => i.freeQuantity > 0
      ? i.freeQuantity
      : i.quantity * ((i.bonusPercentage ?? 0) / 100);

  Future<void> _move(SupplyOrderStatus next, {String? confirmText}) async {
    if (confirmText != null) {
      final isReject = next == SupplyOrderStatus.cancelled;
      final ok = await AppDialog.confirm(
        context,
        title: next.label,
        message: confirmText,
        confirmLabel: isReject ? 'رفض' : 'تأكيد',
        cancelLabel: 'تراجع',
        danger: isReject,
      );
      if (!ok) return;
    }

    setState(() => _busy = true);
    try {
      await ref
          .read(supplyOrderRepositoryProvider)
          .updateOrderStatus(widget.orderId, next);
      if (!mounted) return;
      AppToast.success(context, 'حُدّثت حالة الطلب إلى «${next.label}»');
      widget.onChanged?.call();
      await _load();
    } catch (e) {
      if (mounted) AppSnackbar.error(context, ApiException.from(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showExportSheet({BuildContext? anchor}) {
    showAppMenu(
      context,
      title: 'تصدير الطلب',
      anchorContext: anchor,
      items: [
        AppMenuItem(
          label: 'تصدير إلى PDF',
          icon: AppIcons.fileText,
          shortcut: 'Ctrl+P',
          onTap: _exportPdf,
        ),
        // Excel لم يُنفَّذ بعد: البند معطَّلٌ يقول سببَه بدل أن يُفتح
        // ثم يعتذر برسالة.
        const AppMenuItem(
          label: 'تصدير إلى Excel',
          icon: AppIcons.fileImport,
          onTap: null,
          disabledReason: 'تصدير Excel قيد التطوير',
        ),
      ],
    );
  }

  Future<void> _exportPdf() async {
    final order = _order;
    if (order == null) return;
    try {
      AppSnackbar.show(context, 'جاري إنشاء PDF...');
      final bytes = await _whBuildOrderPdf(order, _history, _itemsTotal, _freeUnits);

      // حفظٌ حيث يختار صاحبه لا حوارُ مشاركة — راجع نظيره في شاشة
      // الصيدلي: الزرّ يقول «تصدير» وكان يفعل مشاركة.
      final path = await saveBytes(
        bytes: bytes,
        fileName: 'طلبية-${order.orderNumber}',
        extension: 'pdf',
      );

      if (mounted && path != null) {
        AppSnackbar.success(context, 'حُفظ الملف: $path');
      }
    } catch (e) {
      if (mounted) AppSnackbar.error(context, 'تعذّر إنشاء PDF');
    }
  }

  /// الإجراءُ الأبرز: المحطّةُ التالية في مسار الطلب.
  ///
  /// يصعد إلى شريط الأوامر زرّاً أساسياً بدل أن يُدفَن في ورقةٍ صاعدة:
  /// «قبول الطلب» هو ما جاء المستخدم من أجله، ولا يصحّ أن يكون نقرتين.
  SupplyOrderStatus? get _primaryNext {
    final o = _order;
    if (o == null) return null;
    final forward = o.status.nextAllowed
        .where((s) => s != SupplyOrderStatus.cancelled)
        .toList();
    return forward.isEmpty ? null : forward.first;
  }

  String _primaryLabel(SupplyOrderStatus s) => switch (s) {
        SupplyOrderStatus.confirmed => 'قبول الطلب',
        SupplyOrderStatus.processing => 'بدء التجهيز',
        SupplyOrderStatus.shipped => 'تأكيد الشحن',
        SupplyOrderStatus.delivered => 'تأكيد التسليم',
        SupplyOrderStatus.completed => 'إغلاق الطلب',
        _ => s.label,
      };

  String _primaryConfirm(SupplyOrderStatus s) => switch (s) {
        SupplyOrderStatus.confirmed =>
          'هل تريد قبول هذا الطلب والالتزام بتجهيزه؟',
        SupplyOrderStatus.processing => 'هل تريد بدء تجهيز هذا الطلب؟',
        SupplyOrderStatus.shipped => 'هل تريد تأكيد شحن هذا الطلب؟',
        SupplyOrderStatus.delivered => 'هل تريد تأكيد تسليم الطلب للصيدلية؟',
        SupplyOrderStatus.completed => 'هل تريد إغلاق هذا الطلب نهائياً؟',
        _ => 'هل تريد تغيير حالة الطلب إلى «${s.label}»؟',
      };

  PreferredSizeWidget _commandBar() {
    final o = _order;
    final next = _primaryNext;

    return AppCommandBar(
      crumbs: [
        if (!widget.embedded)
          Crumb('الطلبات', onTap: () => Navigator.of(context).maybePop()),
        Crumb(o == null ? 'تفاصيل الطلب' : 'طلب رقم ${o.orderNumber}'),
      ],
      status: o == null
          ? null
          : StatusBadge(label: o.status.label, tone: whOrderTone(o.status)),
      showRefresh: true,
      onRefresh: _loading ? null : _load,
      actions: [
        AppToolbarButton(
          label: 'تصدير',
          icon: AppIcons.fileText,
          shortcut: 'Ctrl+P',
          onPressed: o == null ? null : _showExportSheet,
        ),
        // فقّاعةُ المحادثة — كأيقونة ماسنجر: تفتح صندوقاً عائماً
        // يُنقَل ويُغلق، والطلبيةُ تحته مقروءة.
        AppChatBubbleButton(
          tooltip: o?.pharmacyTenantId == null
              ? 'لا حساب صيدليةٍ مرتبطٌ بهذا الطلب'
              : 'مراسلة ${o?.pharmacyName ?? 'الصيدلية'}',
          enabled: o?.pharmacyTenantId != null && !_busy,
          onPressed: _contactPharmacy,
        ),
        Builder(
          builder: (btnContext) => AppToolbarButton(
            label: 'خيارات',
            icon: AppIcons.sliders,
            iconOnly: true,
            tooltip: 'خيارات الطلب',
            onPressed: (o == null || _busy)
                ? null
                : () => _showActionsSheet(anchor: btnContext),
          ),
        ),
        if (next != null)
          AppToolbarButton(
            label: _primaryLabel(next),
            icon: AppIcons.check,
            primary: true,
            onPressed: _busy
                ? null
                : () => _move(next, confirmText: _primaryConfirm(next)),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = AppScreenIntents(
      onRefresh: _loading ? null : _load,
      onExport: _order == null ? null : _showExportSheet,
      child: _buildBody(),
    );

    // مُضمَّنةً: عمودٌ بلا `Scaffold` — الهيكلُ من حولها قائمٌ أصلاً،
    // و`Scaffold` داخل `Scaffold` يضاعف الأسطح والحشوات.
    if (widget.embedded) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _commandBar(),
          Expanded(child: body),
        ],
      );
    }

    return Scaffold(appBar: _commandBar(), body: body);
  }

  Widget _buildBody() {
    if (_loading) return const AppDetailSkeleton();
    if (_error != null) return ErrorState.of(_error!, onRetry: _load);

    final o = _order!;
    final cs = context.colors;
    final tk = context.tokens;

    return LayoutBuilder(
      builder: (context, box) {
        // عمودُ السعر يسقط حين يضيق اللوح — وهو يُفتح داخل التقسيم
        // بنصف عرض المحتوى. والإجماليُّ يبقى: هو ما يُقرأ.
        final roomy = box.maxWidth >= 620;

        return ListView(
          padding: EdgeInsets.fromLTRB(context.pageGutter, AppSpacing.md,
              context.pageGutter, AppSpacing.x3l),
          children: [
            _MetaStrip(order: o),

            const SizedBox(height: AppSpacing.xl),
            AppSectionHeader(
              title: 'أصناف الطلب',
              appIcon: AppIcons.pill,
              trailing: Text(
                '${o.items.length} ${o.items.length == 1 ? 'صنف' : 'صنفاً'}',
                style: context.text.bodySmall?.copyWith(color: tk.hint),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),

            // جدولٌ مرقَّم لا بطاقاتٌ متراصّة.
            //
            // كان كلُّ صنفٍ بطاقةً فيها سطرٌ واحد يجمع الكميةَ والبونصَ
            // والنسبةَ في جملةٍ واحدة: «10 عبوة + 2 مجاناً (بونص ٢٠٪)».
            // وهو مقروءٌ لصنفٍ واحد، ولا يُقارَن حين تكون الأصناف عشرين:
            // لا عمودَ يُمسَح بالعين، ولا ترقيمَ يُشار إليه في محادثة
            // («الصنف الثالث بديله متاح؟»).
            _ItemsTable(
              items: o.items,
              currency: _currency,
              freeOf: _freeOf,
              showUnitPrice: roomy,
            ),

            const SizedBox(height: AppSpacing.lg),

            // الإجماليُّ لا يأخذ عرضَ الشاشة: أربعةُ أرقامٍ في بطاقةٍ
            // بعرض ألفٍ ومئتين فراغٌ يحيط برقم.
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: AppCard(
                  child: Column(
                    children: [
                      _SummaryRow(
                          label: 'قيمة الأصناف',
                          value: formatMoneyWith(_itemsTotal, _currency)),
                      if (_freeUnits > 0) ...[
                        const SizedBox(height: 4),
                        _SummaryRow(
                          label: 'كميات مجانية (بونص)',
                          value: '${formatQuantity(_freeUnits)} عبوة',
                          valueColor: tk.goldStrong,
                        ),
                      ],
                      const SizedBox(height: AppSpacing.xs),
                      Divider(height: 1, color: cs.outline),
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: [
                          Expanded(
                              child: Text('إجمالي الطلب',
                                  style: context.text.titleSmall)),
                          Text(formatMoneyWith(_itemsTotal, _currency),
                              style: context.priceBrandStyle),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

            if (o.notes != null && o.notes!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              AppSectionHeader(
                  title: 'ملاحظات الصيدلية', appIcon: AppIcons.messageSquare),
              const SizedBox(height: AppSpacing.sm),
              AppCard(
                child: Text(o.notes!, style: context.text.bodyMedium),
              ),
            ],

            // ── «مسار الطلب» حُذف ──────────────────────────────────────
            // كان سطوراً من «مؤكَّدة ← قيد التجهيز · فلان · أمس» في ذيل
            // الشاشة. وحالةُ الطلب الآن في شريط الأوامر، وما قبلها سجلٌّ
            // لا يُتَّخذ عليه قرار — ومن أراده فهو في ملفّ الـPDF.
            //
            // والسجلُّ ما يزال يُجلَب: التصديرُ يحمله.
          ],
        );
      },
    );
  }

  /// يفتح محادثة الصيدلية **بجانب** الطلب لا بدلاً منه.
  ///
  /// المراسلةُ أثناء مراجعة الطلبية سؤالٌ عن سطرٍ فيها: «الصنف الثالث
  /// بديله متاح؟». ودفعُ شاشةِ محادثةٍ كاملة يُخفي الطلب الذي يُسأل
  /// عنه، فيُكتَب السؤال من الذاكرة ثم يُرجَع للتأكّد. واللوحُ الجانبي
  /// يُبقي الاثنين في العين معاً.
  ///
  /// وعلى الهاتف يبقى الدفع: اللوحُ هناك يترك عموداً لا ينفع أيّاً منهما.
  Future<void> _contactPharmacy() async {
    final order = _order!;
    if (order.pharmacyTenantId == null) return;
    setState(() => _busy = true);
    try {
      final conv = await ref
          .read(whConversationRepositoryProvider)
          .openConversation(otherPartyId: order.pharmacyTenantId!);
      if (!mounted) return;

      // نافذةٌ عائمة لا لوحٌ مثبَّت: الطلبيةُ تبقى مقروءةً كاملةً،
      // والصندوقُ يُزاح بترويسته إن غطّى السطرَ المسؤولَ عنه.
      AppFloatingWindow.open(
        context,
        id: 'chat-${conv.id}',
        title: conv.otherPartyName,
        subtitle: 'بشأن الطلب ${order.orderNumber}',
        size: const Size(400, 520),
        builder: (_) => ConversationChatPage(
          conversationId: conv.id,
          title: conv.otherPartyName,
          isWarehouse: true,
          otherPartyId: conv.otherPartyId,
          otherPartyType: conv.otherPartyType,
          embedded: true,
          // النافذةُ تحمل الاسمَ في ترويستها، فلا تُرسَم ترويستان.
          showHeader: false,
        ),
      );
    } catch (e) {
      if (mounted) AppToast.error(context, ApiException.from(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// بنودُ قائمة الطلب — تُبنى مرّةً وتُستعمل في موضعين: زرّ «⋯» في
  /// الشاشة، والزرّ الأيمن على صفّ الطلب في القائمة.
  List<AppMenuItem> orderMenuItems() {
    final o = _order!;
    final next = o.status.nextAllowed;
    final forward =
        next.where((s) => s != SupplyOrderStatus.cancelled).toList();
    final canReject = next.contains(SupplyOrderStatus.cancelled);

    return [
      AppMenuItem(
        label: 'تواصل مع الصيدلية',
        icon: AppIcons.messageSquare,
        onTap: o.pharmacyTenantId != null ? _contactPharmacy : null,
        disabledReason: o.pharmacyTenantId == null
            ? 'لا حساب صيدليةٍ مرتبطٌ بهذا الطلب'
            : null,
      ),
      if (forward.isNotEmpty) const AppMenuItem.separator(),
      for (final s in forward)
        AppMenuItem(
          label: switch (s) {
            SupplyOrderStatus.confirmed => 'قبول الطلب',
            SupplyOrderStatus.processing => 'بدء التجهيز',
            SupplyOrderStatus.shipped => 'تأكيد الشحن',
            SupplyOrderStatus.delivered => 'تأكيد التسليم',
            SupplyOrderStatus.completed => 'إغلاق الطلب',
            _ => s.label,
          },
          icon: AppIcons.check,
          onTap: () => _move(
            s,
            confirmText: switch (s) {
              SupplyOrderStatus.confirmed =>
                'هل تريد قبول هذا الطلب والالتزام بتجهيزه؟',
              SupplyOrderStatus.processing =>
                'هل تريد بدء تجهيز هذا الطلب؟',
              SupplyOrderStatus.shipped => 'هل تريد تأكيد شحن هذا الطلب؟',
              SupplyOrderStatus.delivered =>
                'هل تريد تأكيد تسليم الطلب للصيدلية؟',
              SupplyOrderStatus.completed =>
                'هل تريد إغلاق هذا الطلب نهائياً؟',
              _ => 'هل تريد تغيير حالة الطلب إلى «${s.label}»؟',
            },
          ),
        ),
      if (canReject) ...[
        const AppMenuItem.separator(),
        AppMenuItem(
          label: 'رفض الطلب',
          icon: AppIcons.x,
          danger: true,
          onTap: () => _move(
            SupplyOrderStatus.cancelled,
            confirmText:
                'سيُبلَّغ الصيدلية برفض الطلب، ولا يمكن التراجع عنه.',
          ),
        ),
      ],
    ];
  }

  void _showActionsSheet({BuildContext? anchor}) {
    showAppMenu(
      context,
      title: 'خيارات الطلب',
      anchorContext: anchor,
      items: orderMenuItems(),
    );
  }

}

/// شريطُ تعريف الطلبية — من طلب وأين ومتى.
///
/// كان بطاقةً بأربعة أسطرٍ مكدّسة تحت بعضها كلٌّ بأيقونته، وهو شكلُ
/// الهاتف: عمودٌ واحد ضيّق. وعلى سطح المكتب تُصفّ الحقول في سطرٍ
/// يُمسَح بنظرة، ويلتفّ متى ضاق.
class _MetaStrip extends StatelessWidget {
  const _MetaStrip({required this.order});

  final SupplyOrderDetail order;

  @override
  Widget build(BuildContext context) {
    final o = order;

    final fields = <List<String>>[
      [
        'الصيدلية',
        [
          o.pharmacyName ?? 'صيدلية',
          if ((o.pharmacyCity ?? '').isNotEmpty) o.pharmacyCity!,
        ].join(' — '),
      ],
      if ((o.pharmacyAddress ?? '').isNotEmpty)
        ['عنوان التسليم', o.pharmacyAddress!],
      ['وصل', formatSmartTimestamp(o.createdOn)],
      if (o.expectedDeliveryDate != null)
        ['التسليم المتوقع', formatSmartTimestamp(o.expectedDeliveryDate!)],
    ];

    return AppCard(
      child: Wrap(
        spacing: AppSpacing.x3l,
        runSpacing: AppSpacing.md,
        children: [
          for (final f in fields) _MetaField(label: f[0], value: f[1]),
        ],
      ),
    );
  }
}

class _MetaField extends StatelessWidget {
  const _MetaField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      // لا تتمدّد بلا حدّ ولا تُسحَق: حقلان في السطر على الأقلّ.
      constraints: const BoxConstraints(maxWidth: 320),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style:
                context.text.labelSmall?.copyWith(color: context.tokens.hint),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: context.text.bodyMedium,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// أعراضُ أعمدة الأصناف — مُعرَّفةٌ مرّةً ليتطابق الرأسُ والصفّ.
const double _colNum = 44;
const int _flexName = 5;
const int _flexQty = 2;
const int _flexBonus = 2;
const int _flexPrice = 2;
const int _flexTotal = 3;

/// جدولُ أصناف الطلبية — مرقَّمٌ، وبعمودٍ لكلِّ رقم.
///
/// ليس [AppDataTable]: ذاك يُمرِّر صفوفَه بنفسه فيلزمه ارتفاعٌ محدود،
/// وهذه الأصنافُ تجري مع تمرير الصفحة. وهي كذلك ليست بياناتٍ تُفرَز
/// ولا تُحدَّد — هي سطورُ فاتورة، وترتيبُها جزءٌ منها.
class _ItemsTable extends StatelessWidget {
  const _ItemsTable({
    required this.items,
    required this.currency,
    required this.freeOf,
    required this.showUnitPrice,
  });

  final List<SupplyOrderItem> items;
  final String currency;
  final double Function(SupplyOrderItem) freeOf;
  final bool showUnitPrice;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;

    if (items.isEmpty) {
      return AppCard(
        child: Text(
          'لا أصناف في هذه الطلبية',
          style: context.text.bodySmall?.copyWith(color: context.tokens.hint),
        ),
      );
    }

    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          _HeaderRow(showUnitPrice: showUnitPrice),
          Divider(height: 1, color: cs.outline),
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) Divider(height: 1, color: cs.outline),
            _ItemRow(
              index: i + 1,
              item: items[i],
              free: freeOf(items[i]),
              currency: currency,
              showUnitPrice: showUnitPrice,
            ),
          ],
        ],
      ),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({required this.showUnitPrice});

  final bool showUnitPrice;

  @override
  Widget build(BuildContext context) {
    final tk = context.tokens;
    final style =
        context.text.labelSmall?.copyWith(color: tk.hint, letterSpacing: 0.3);

    return Container(
      color: tk.surfaceAlt,
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      child: Row(
        children: [
          SizedBox(width: _colNum, child: Text('#', style: style)),
          Expanded(flex: _flexName, child: Text('الصنف', style: style)),
          Expanded(
            flex: _flexQty,
            child: Text('المطلوب', style: style, textAlign: TextAlign.end),
          ),
          Expanded(
            flex: _flexBonus,
            child: Text('البونص', style: style, textAlign: TextAlign.end),
          ),
          if (showUnitPrice)
            Expanded(
              flex: _flexPrice,
              child:
                  Text('سعر الوحدة', style: style, textAlign: TextAlign.end),
            ),
          Expanded(
            flex: _flexTotal,
            child: Text('الإجمالي', style: style, textAlign: TextAlign.end),
          ),
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.index,
    required this.item,
    required this.free,
    required this.currency,
    required this.showUnitPrice,
  });

  final int index;
  final SupplyOrderItem item;
  final double free;
  final String currency;
  final bool showUnitPrice;

  @override
  Widget build(BuildContext context) {
    final tk = context.tokens;
    final maker = item.manufacturerName;

    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      child: Row(
        children: [
          // الرقمُ يُشار إليه: «الصنف الثالث بديله متاح؟».
          SizedBox(
            width: _colNum,
            child: Text(
              '$index',
              style: context.text.bodySmall?.copyWith(
                color: tk.hint,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Expanded(
            flex: _flexName,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item.medicineName,
                  style: context.text.bodyMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (maker != null && maker.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    maker,
                    style: context.text.labelSmall?.copyWith(color: tk.hint),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            flex: _flexQty,
            child: Text(
              '${formatQuantity(item.quantity)} ${item.unit}',
              style: context.text.bodyMedium,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(
            flex: _flexBonus,
            // شرطةٌ لا فراغ: الفراغُ يُقرأ «لم يُحسَب»، والشرطةُ تقول
            // «لا بونصَ هنا».
            child: free <= 0
                ? Text(
                    '—',
                    style: context.text.bodySmall?.copyWith(color: tk.hint),
                    textAlign: TextAlign.end,
                  )
                : Text(
                    '+${formatQuantity(free)}',
                    style: context.text.bodyMedium?.copyWith(
                      color: tk.goldStrong,
                      fontWeight: FontWeight.w700,
                    ),
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
          ),
          if (showUnitPrice)
            Expanded(
              flex: _flexPrice,
              child: Text(
                item.agreedUnitPrice == null
                    ? '—'
                    : formatAmount(item.agreedUnitPrice!, currency),
                style: context.text.bodySmall?.copyWith(color: tk.hint),
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          Expanded(
            flex: _flexTotal,
            child: Text(
              item.agreedUnitPrice == null
                  ? '—'
                  : formatMoneyWith(
                      item.agreedUnitPrice! * item.quantity, currency),
              style: context.text.bodyMedium,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value, this.valueColor});
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final tk = context.tokens;
    return Row(
      children: [
        Expanded(
            child: Text(label,
                style: context.text.bodySmall?.copyWith(color: tk.hint))),
        Text(value,
            style: context.text.bodyMedium?.copyWith(color: valueColor)),
      ],
    );
  }
}

double _whFreeUnitsOf(SupplyOrderItem i) => i.freeQuantity > 0
    ? i.freeQuantity
    : i.quantity * ((i.bonusPercentage ?? 0) / 100);

Future<Uint8List> _whBuildOrderPdf(
  SupplyOrderDetail order,
  List<StatusHistoryItem> history,
  double total,
  double freeUnits,
) async {
  final base = await PdfGoogleFonts.cairoRegular();
  final bold = await PdfGoogleFonts.cairoBold();
  final doc = pw.Document();

  const brand = PdfColor.fromInt(0xFF042623);
  const brandLight = PdfColor.fromInt(0xFFE2EDEB);
  const rowAlt = PdfColor.fromInt(0xFFF4F7F7);
  const grey = PdfColors.grey700;

  final currency = order.currency;
  final currencyTag = currencySymbol(currency);
  final dateStr = order.createdOn.toLocal().toString().split(' ').first;

  double totalBonus = 0;
  for (final i in order.items) {
    if (i.agreedUnitPrice == null) continue;
    totalBonus += _whFreeUnitsOf(i) * i.agreedUnitPrice!;
  }
  final netAmount = total - totalBonus;

  doc.addPage(
    pw.MultiPage(
      textDirection: pw.TextDirection.rtl,
      theme: pw.ThemeData.withFont(base: base, bold: bold),
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.symmetric(horizontal: 32, vertical: 40),
      footer: (ctx) => pw.Align(
        alignment: pw.Alignment.center,
        child: pw.Text(
          'صفحة ${ctx.pageNumber} من ${ctx.pagesCount}',
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
        ),
      ),
      build: (ctx) => [
        // ── رأس الفاتورة ──────────────────────────────────────────────────
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(order.warehouseName,
                      style: pw.TextStyle(
                          fontSize: 22,
                          fontWeight: pw.FontWeight.bold,
                          color: brand)),
                  pw.SizedBox(height: 2),
                  pw.Text('فاتورة توريد رسمية',
                      style: pw.TextStyle(fontSize: 13, color: brand)),
                  if (order.warehouseCity.isNotEmpty) ...[
                    pw.SizedBox(height: 2),
                    pw.Text('مدينة ${order.warehouseCity}',
                        style: const pw.TextStyle(fontSize: 11, color: grey)),
                  ],
                  if (order.warehousePhone.isNotEmpty) ...[
                    pw.SizedBox(height: 2),
                    pw.Text(order.warehousePhone,
                        style: const pw.TextStyle(fontSize: 11, color: grey)),
                  ],
                ],
              ),
            ),
            pw.SizedBox(width: 16),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: pw.BoxDecoration(
                color: brand,
                borderRadius:
                    const pw.BorderRadius.all(pw.Radius.circular(10)),
              ),
              child: pw.Text('توريد',
                  style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.white)),
            ),
          ],
        ),

        pw.SizedBox(height: 10),
        pw.Divider(color: brand, thickness: 1.5),
        pw.SizedBox(height: 8),

        // ── بيانات الطلبية والعميل ────────────────────────────────────────
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  _whPdfMeta('العميل', order.pharmacyName ?? '—', base, bold),
                  pw.SizedBox(height: 4),
                  if ((order.pharmacyCity ?? '').isNotEmpty)
                    _whPdfMeta('المدينة', order.pharmacyCity!, base, bold),
                ],
              ),
            ),
            pw.SizedBox(width: 24),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                _whPdfMeta('رقم الطلبية', order.orderNumber, base, bold),
                pw.SizedBox(height: 4),
                _whPdfMeta('التاريخ', dateStr, base, bold),
                pw.SizedBox(height: 4),
                _whPdfMeta('العملة', currencyTag, base, bold),
              ],
            ),
          ],
        ),

        pw.SizedBox(height: 14),

        // ── جدول الأصناف ─────────────────────────────────────────────────
        pw.TableHelper.fromTextArray(
          headers: pdfRtlRow([
            '#',
            'الصنف',
            'السعر ($currencyTag)',
            'العدد',
            'الإجمالي ($currencyTag)',
            'البونص ($currencyTag)',
          ]),
          data: order.items.asMap().entries.map((e) {
            final idx = e.key + 1;
            final i = e.value;
            final lineTotal = (i.agreedUnitPrice ?? 0) * i.quantity;
            final bonusVal = i.agreedUnitPrice == null
                ? 0.0
                : _whFreeUnitsOf(i) * i.agreedUnitPrice!;
            return pdfRtlRow([
              '$idx',
              i.medicineName,
              i.agreedUnitPrice == null
                  ? '—'
                  : formatAmount(i.agreedUnitPrice!, currency),
              formatQuantity(i.quantity),
              i.agreedUnitPrice == null ? '—' : formatAmount(lineTotal, currency),
              bonusVal > 0 ? formatAmount(bonusVal, currency) : '0',
            ]);
          }).toList(),
          headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
              fontSize: 10),
          headerDecoration: const pw.BoxDecoration(color: brand),
          cellAlignment: pw.Alignment.center,
          cellStyle: const pw.TextStyle(fontSize: 10),
          oddRowDecoration: const pw.BoxDecoration(color: rowAlt),
          border: pw.TableBorder.all(color: brandLight, width: 0.5),
          // الأوزان تُقلَب مع الصفوف: لو قُلب أحدهما وحده لوقع وزنُ
          // «الصنف» العريض على عمود «#» الضيّق.
          columnWidths: pdfRtlWidths(6, {
            0: const pw.FixedColumnWidth(28),
            1: const pw.FlexColumnWidth(3),
            2: const pw.FlexColumnWidth(1.4),
            3: const pw.FixedColumnWidth(38),
            4: const pw.FlexColumnWidth(1.4),
            5: const pw.FlexColumnWidth(1.2),
          }),
        ),

        // صف المجموع الكلي
        pw.Container(
          decoration: const pw.BoxDecoration(color: brandLight),
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: pw.Row(
            children: [
              pw.Expanded(
                flex: 5,
                child: pw.Text('المجموع الكلي',
                    style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold, fontSize: 11),
                    textAlign: pw.TextAlign.right),
              ),
              pw.SizedBox(width: 4),
              pw.Expanded(
                flex: 1,
                child: pw.Text(formatAmount(total, currency),
                    style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold, fontSize: 11),
                    textAlign: pw.TextAlign.center),
              ),
              pw.Expanded(
                flex: 1,
                child: pw.Text(
                    totalBonus > 0 ? formatAmount(totalBonus, currency) : '0',
                    style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold, fontSize: 11),
                    textAlign: pw.TextAlign.center),
              ),
            ],
          ),
        ),

        pw.SizedBox(height: 14),

        // ── ملخص المبالغ + ملاحظات ────────────────────────────────────────
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              flex: 5,
              child: pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: brandLight, width: 1),
                  borderRadius:
                      const pw.BorderRadius.all(pw.Radius.circular(6)),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('ملاحظات:',
                        style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold, fontSize: 11)),
                    pw.SizedBox(height: 6),
                    pw.Text('- الأسعار شاملة الضريبة.',
                        style: const pw.TextStyle(fontSize: 10, color: grey)),
                    pw.Text('- يُمنع إعادة الصرف إلا بموافقة خطية.',
                        style: const pw.TextStyle(fontSize: 10, color: grey)),
                    pw.Text(
                        '- يُرجى التأكد من مطابقة الأصناف عند الاستلام.',
                        style: const pw.TextStyle(fontSize: 10, color: grey)),
                    if (order.notes != null && order.notes!.isNotEmpty)
                      pw.Text('- ${order.notes}',
                          style: const pw.TextStyle(fontSize: 10, color: grey)),
                  ],
                ),
              ),
            ),
            pw.SizedBox(width: 12),
            pw.Expanded(
              flex: 4,
              child: pw.Container(
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: brandLight, width: 1),
                  borderRadius:
                      const pw.BorderRadius.all(pw.Radius.circular(6)),
                ),
                child: pw.Column(
                  children: [
                    _whSummaryRow('إجمالي الأصناف',
                        formatMoneyWith(total, currency), base, bold),
                    pw.Divider(color: brandLight, thickness: 0.5),
                    _whSummaryRow('إجمالي الحسم', '0', base, bold),
                    pw.Divider(color: brandLight, thickness: 0.5),
                    _whSummaryRow(
                        'إجمالي البونص',
                        totalBonus > 0
                            ? formatMoneyWith(totalBonus, currency)
                            : '0',
                        base,
                        bold),
                    pw.Divider(color: brand, thickness: 1),
                    _whSummaryRow('المبلغ المستحق',
                        formatMoneyWith(netAmount, currency), base, bold,
                        isHeader: true),
                  ],
                ),
              ),
            ),
          ],
        ),

        pw.SizedBox(height: 18),

        // ── سجل حالات الطلبية ────────────────────────────────────────────
        if (history.isNotEmpty) ...[
          pw.Text('سجل حالات الطلبية',
              style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                  color: brand)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: pdfRtlRow(['الحالة السابقة', 'الحالة الجديدة', 'بواسطة', 'التاريخ']),
            data: history
                .map((h) => [
                      h.oldStatus.label,
                      h.newStatus.label,
                      h.changedByName,
                      h.changedAt.toLocal().toString().substring(0, 16),
                    ])
                .toList(),
            headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
                fontSize: 9),
            headerDecoration: const pw.BoxDecoration(color: brand),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellAlignment: pw.Alignment.center,
            border: pw.TableBorder.all(color: brandLight, width: 0.5),
          ),
          pw.SizedBox(height: 18),
        ],

        // ── توقيعات ───────────────────────────────────────────────────────
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('مستلم الصيدلية',
                    style: const pw.TextStyle(fontSize: 11, color: grey)),
                pw.SizedBox(height: 20),
                pw.Container(width: 100, height: 1, color: grey),
              ],
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text('مندوب التسليم',
                    style: const pw.TextStyle(fontSize: 11, color: grey)),
                pw.SizedBox(height: 20),
                pw.Container(width: 100, height: 1, color: grey),
              ],
            ),
          ],
        ),

        pw.SizedBox(height: 20),

        // ── تذييل ─────────────────────────────────────────────────────────
        pw.Container(
          decoration: pw.BoxDecoration(
            color: brandLight,
            borderRadius:
                const pw.BorderRadius.all(pw.Radius.circular(8)),
          ),
          padding:
              const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              pw.Text(
                'تم عبر منصة توريد الإلكترونية',
                style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                    color: brand),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  return doc.save();
}

pw.Widget _whPdfMeta(
    String label, String value, pw.Font base, pw.Font bold) {
  return pw.RichText(
    text: pw.TextSpan(children: [
      pw.TextSpan(
          text: '$label:  ',
          style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
      pw.TextSpan(text: value, style: const pw.TextStyle(fontSize: 11)),
    ]),
  );
}

pw.Widget _whSummaryRow(String label, String value, pw.Font base, pw.Font bold,
    {bool isHeader = false}) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label,
            style: pw.TextStyle(
              fontSize: isHeader ? 11 : 10,
              fontWeight:
                  isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: isHeader
                  ? const PdfColor.fromInt(0xFF042623)
                  : PdfColors.grey700,
            )),
        pw.Text(value,
            style: pw.TextStyle(
              fontSize: isHeader ? 12 : 10,
              fontWeight:
                  isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
            )),
      ],
    ),
  );
}
