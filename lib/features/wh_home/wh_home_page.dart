import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tawrid_app/app/router/routes.dart';
import 'package:tawrid_app/app/theme/app_spacing.dart';
import 'package:tawrid_app/app/theme/app_tokens_ext.dart';
import 'package:tawrid_app/core/network/api_exception.dart';
import 'package:tawrid_app/models/enums.dart';
import 'package:tawrid_app/models/sales_offer_models.dart';
import 'package:tawrid_app/models/supply_order_models.dart';
import 'package:tawrid_app/repositories/notification_repository.dart';
import 'package:tawrid_app/repositories/sales_offer_repository.dart';
import 'package:tawrid_app/repositories/supply_order_repository.dart';
import 'package:tawrid_app/shared/ui/ui.dart';
import 'package:tawrid_app/shared/widgets/offer_summary_card.dart';
import 'package:tawrid_app/shared/utils/money.dart';
import 'package:tawrid_app/shared/utils/relative_time.dart';
import 'package:tawrid_app/shared/widgets/app_states.dart';

import 'package:tawrid_app/features/wh_orders/wh_orders_page.dart' show whOrderTone;

// الصفحة الرئيسية للمستودع (Figma: المستودع / الرئيسية).
//
// لوحة عمل لا فيد: أربعة عدّادات تقول ما ينتظر قراراً، تنبيه للعروض
// المقاربة على الانتهاء، إجراء رئيسي واحد (إنشاء عرض)، ثم الطلبات
// الجديدة — وهي ما يُفتح التطبيق لأجله صباحاً.
class WhHomePage extends ConsumerStatefulWidget {
  const WhHomePage({super.key});

  @override
  ConsumerState<WhHomePage> createState() => _WhHomePageState();
}

class _WhHomePageState extends ConsumerState<WhHomePage> {
  List<SupplyOrderSummary> _orders = const [];
  List<SalesOfferSummary> _offers = const [];

  bool _loading = true;
  ApiException? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    setState(() {
      if (!silent) _loading = true;
      _error = null;
    });
    try {
      // الطلبات هي جوهر الشاشة، فهي وحدها التي يُسقط فشلها الصفحة.
      // مئتان لا خمسون: العدّاداتُ كانت تكفيها آخرُ خمسين، أمّا
      // مخطّطُ أسبوعين فيحتاج أن تُغطّي الصفحةُ الأسبوعين فعلاً —
      // وإلّا رسم أيّاماً خاويةً لأن طلباتها خارج الصفحة لا لأنها
      // كانت خاوية.
      final orders = await ref
          .read(supplyOrderRepositoryProvider)
          .getWarehouseOrders(limit: _ordersWindow);

      // العدّادات الجانبية تتحمّل الفشل: عدّادٌ صفر أهون من شاشة خطأ.
      List<SalesOfferSummary> offers;
      try {
        offers = await ref.read(salesOfferRepositoryProvider).getMyOffers(limit: 50);
      } catch (_) {
        offers = const [];
      }

      if (!mounted) return;
      setState(() {
        _orders = orders;
        _offers = offers;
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

  /// كم طلبيةً نجلب. راجع تعليق الجلب.
  static const int _ordersWindow = 200;

  /// طولُ المخطّط بالأيام.
  static const int _chartDays = 14;

  int get _newOrders =>
      _orders.where((o) => o.status == SupplyOrderStatus.pending).length;

  /// أوّلُ ساعةٍ من يومٍ — به تُقارن التواريخ بلا أثرٍ للوقت.
  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  /// آخرُ يومٍ نثق أنّ طلباته كاملةٌ عندنا.
  ///
  /// الخادمُ يردّ الأحدثَ أوّلاً ويقطع عند [_ordersWindow]. فإن امتلأت
  /// الصفحةُ فثمّةَ طلباتٌ أقدمُ لم تصلنا، وأقدمُ ما وصل يومُه ناقصٌ
  /// بالضرورة — وما قبله مفقودٌ كلُّه.
  ///
  /// فنقطع المخطّطَ عند اليوم الذي يليه، ولا نرسم عموداً نعلم أنّه
  /// يكذب. ومخطّطٌ أقصرُ صادقٌ خيرٌ من مخطّطٍ كاملِ الطول يقول إنّ
  /// الحركةَ هدأت وإنّما هدأ جلبُنا.
  DateTime? get _completeFrom {
    if (_orders.length < _ordersWindow) return null;
    final oldest = _orders
        .map((o) => o.createdOn)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    return _day(oldest).add(const Duration(days: 1));
  }

  /// طلباتُ كلِّ يومٍ في المدّة المرسومة.
  List<ChartBar> get _dailyBars {
    final today = _day(DateTime.now());
    final floor = _completeFrom;

    final bars = <ChartBar>[];
    for (var i = _chartDays - 1; i >= 0; i--) {
      final d = today.subtract(Duration(days: i));
      if (floor != null && d.isBefore(floor)) continue;

      final n = _orders.where((o) => _day(o.createdOn) == d).length;
      bars.add(ChartBar(
        value: n,
        label: '${d.day}',
        emphasized: d == today,
        tooltip: '${_arabicDate(d)} — ${n == 0 ? 'لا طلبات' : '$n طلبية'}',
      ));
    }
    return bars;
  }

  /// ما يُكتب تحت عنوان المخطّط — مداه كما هو لا كما أردناه.
  ///
  /// حين يُقتطع المدى لنقص البيانات يُقال ذلك صراحةً، فلا يقرأ
  /// صاحبُ المستودع «أسبوعين» ويرى عشرةَ أعمدة فيحسبها أيّاماً خاوية.
  String get _chartSubtitle {
    final n = _dailyBars.length;
    if (n >= _chartDays) return 'آخر $_chartDays يوماً';
    return 'آخر $n يوماً — وما قبلها خارج ما جُلب';
  }

  static String _arabicDate(DateTime d) =>
      '${d.day}/${d.month}';

  /// عددُ الطلبات في آخر [days] يوماً.
  int _ordersIn(int days, {int offsetDays = 0}) {
    final today = _day(DateTime.now());
    final end = today.subtract(Duration(days: offsetDays));
    final start = end.subtract(Duration(days: days - 1));
    return _orders.where((o) {
      final d = _day(o.createdOn);
      return !d.isBefore(start) && !d.isAfter(end);
    }).length;
  }

  /// نسبةُ تغيُّر الأسبوع عن سابقه.
  ///
  /// تُردّ `null` حين لا سابقةَ تُقاس: أسبوعٌ ماضٍ بلا طلبٍ واحد لا
  /// يُقسَم عليه، و«زيادةُ ما لا نهاية» ليست خبراً يُقرأ. ويُردّ
  /// `null` كذلك إن كان الأسبوعُ السابق خارج ما جلبناه، فلا نقارن
  /// بما لم نره.
  double? get _weeklyDelta {
    final floor = _completeFrom;
    if (floor != null) {
      final needed = _day(DateTime.now()).subtract(const Duration(days: 13));
      if (needed.isBefore(floor)) return null;
    }
    final prev = _ordersIn(7, offsetDays: 7);
    if (prev == 0) return null;
    final now = _ordersIn(7);
    return (now - prev) / prev * 100;
  }

  /// مبيعاتُ آخر سبعة أيام — الملغاةُ لا تُحسَب.
  double get _weeklySales {
    final today = _day(DateTime.now());
    final start = today.subtract(const Duration(days: 6));
    return _orders
        .where((o) =>
            o.status != SupplyOrderStatus.cancelled &&
            !_day(o.createdOn).isBefore(start))
        .fold<double>(0, (sum, o) => sum + (o.totalAmount ?? 0));
  }

  /// عملةُ العرض — عملةُ أحدث طلبية، وإلّا الليرة.
  String get _currency =>
      _orders.isEmpty ? 'SYP' : _orders.first.currency;

  /// شرائحُ مسار العمل — المفتوحةُ وحدها.
  ///
  /// المسلَّمةُ والمكتملةُ والملغاةُ خارجَه: المسارُ يقول «أين يقف
  /// عملُك الآن»، وما أُغلق لا يقف في مكان.
  List<PipelineSegment> _pipeline(BuildContext context) {
    final tk = context.tokens;
    int n(SupplyOrderStatus s) =>
        _orders.where((o) => o.status == s).length;

    return [
      PipelineSegment(
        label: 'بانتظار التأكيد',
        count: n(SupplyOrderStatus.pending),
        color: tk.warning,
        onTap: () => context.go(TRoutes.whOrders),
      ),
      PipelineSegment(
        label: 'مؤكَّدة',
        count: n(SupplyOrderStatus.confirmed),
        color: tk.info,
        onTap: () => context.go(TRoutes.whOrders),
      ),
      PipelineSegment(
        label: 'قيد التجهيز',
        count: n(SupplyOrderStatus.processing),
        color: context.colors.primary,
        onTap: () => context.go(TRoutes.whOrders),
      ),
      PipelineSegment(
        label: 'مشحونة',
        count: n(SupplyOrderStatus.shipped),
        color: tk.gold,
        onTap: () => context.go(TRoutes.whOrders),
      ),
    ];
  }

  List<SalesOfferSummary> get _activeOffers =>
      _offers.where((o) => o.status == SalesOfferStatus.active).toList();

  /// العروض المُنشأة ولم تُنشَر بعد — أكثرها يأتي من الاستيراد.
  ///
  /// كانت تختفي من الرئيسية تماماً: العدّاد يحصي السارية وحدها، فمستودعٌ
  /// استورد ملفاً وأنشأ منه ثلاثة عروضٍ يقرأ «٠ عرضاً سارياً» فيظنّ أن
  /// شيئاً لم يُنشأ. والمسوّدة ليست عدماً — هي عرضٌ جاهز ينقصه قرار نشر.
  List<SalesOfferSummary> get _draftOffers =>
      _offers.where((o) => o.status == SalesOfferStatus.draft).toList();

  // «يقارب على الانتهاء» = ثلاثة أيام أو أقل، نفس عتبة بطاقة العرض.
  // العرض الثابت لا يُحتسب هنا: لا مهلة له توشك.
  List<SalesOfferSummary> get _expiringOffers =>
      _activeOffers.where((o) => isOfferExpiringSoon(o.expiresAt)).toList();

  /// إجراءات اللوحة — عنوانٌ وشرحٌ وطريق.
  ///
  /// تُبنى هنا لا في المكوّن: بعضها يُعيد تحميل الصفحة عند العودة منها
  /// (العرض المُنشأ والمخزون المستورَد يُغيّران العدّادات)، وذلك شأن
  /// الصفحة لا شأن بطاقةٍ تُرسَم.
  List<_HomeAction> _actions(BuildContext context) => [
        _HomeAction(
          title: 'إنشاء عرض جديد',
          description:
              'تنتقي أصنافاً من «أدويتي» وتضبط سعرها وبونصها ومدّتها '
              'والمناطق التي تراه.',
          icon: AppIcons.plus,
          onTap: () async {
            await context.push(TRoutes.whCreateOffer);
            if (mounted) await _load(silent: true);
          },
        ),
        _HomeAction(
          title: 'استيراد مخزون من ملف',
          description:
              'ارفع ملف أسعارك ويتولّى الوكيل الباقي: يقرأ الأعمدة، '
              'ويُدخل الأصنافَ في «أدويتي»، ويُنشئ العروض من خصومها.',
          icon: AppIcons.fileImport,
          featured: true,
          badge: 'الأسرع',
          onTap: () async {
            await context.push(TRoutes.whImportInventory);
            if (mounted) await _load(silent: true);
          },
        ),
        // ── «أدويتي» و«الطلبيات الواردة» و«عروضي» رحلت من هنا ──────
        // ثلاثةُ أزرارٍ تفتح ثلاثَ شاشاتٍ يحملها الشريطُ الجانبي
        // الدائم على يمين النافذة. والزرُّ الذي يفعل ما تفعله نقرةٌ
        // أقرب منه ليس اختصاراً — هو ازدحامٌ يُبعد ما لا بديلَ عنه.
        //
        // وما بقي ليس له مدخلٌ في الشجرة: «إنشاء عرض» و«استيراد
        // مخزون» إجراءان يبدآن عملاً، لا وجهتان يُنتقل إليهما.
      ];

  @override
  Widget build(BuildContext context) {
    final unread = ref.watch(whUnreadCountProvider).value ?? 0;

    // اسمُ المستودع وتحيّتُه يحملهما الشريطُ الجانبي أصلاً (ترويستُه
    // وهويّةُ المستخدم أسفله)، فشريطُ ترحيبٍ يُكرّرهما فوق كل شاشةٍ
    // رئيسية حشوٌ على سطح المكتب. وما يبقى هنا هو الإجراء: الإشعارات
    // والتحديث.
    return Scaffold(
      appBar: AppCommandBar(
        crumbs: const [Crumb('الرئيسية')],
        showRefresh: true,
        onRefresh: _loading ? null : _load,
        actions: [
          AppToolbarButton(
            label: unread > 0 ? 'الإشعارات ($unread)' : 'الإشعارات',
            icon: AppIcons.bell,
            tooltip: unread > 0
                ? '$unread إشعاراً غير مقروء'
                : 'لا إشعارات جديدة',
            onPressed: () => context.push(TRoutes.whNotifications),
          ),
        ],
      ),
      body: AppScreenIntents(
        onRefresh: _loading ? null : _load,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const AppDetailSkeleton();
    if (_error != null) return ErrorState.of(_error!, onRetry: _load);

    final newOrders =
        _orders.where((o) => o.status == SupplyOrderStatus.pending).toList();
    final expiring = _expiringOffers;

    final drafts = _draftOffers;
    final gutter = context.pageGutter;

    final counters = <Widget>[
      SummaryCounter(
        value: '$_newOrders',
        label: 'طلبات جديدة',
        icon: AppIcons.clipboardList,
        onTap: () => context.go(TRoutes.whOrders),
      ),
      // طلباتُ الأسبوع ونسبتُها إلى الأسبوع قبله: الرقمُ المجرّد لا
      // يقول إن كان الأسبوعُ جيّداً، وإنّما يقوله الفرق.
      SummaryCounter(
        value: '${_ordersIn(7)}',
        label: 'طلبية هذا الأسبوع',
        icon: AppIcons.clock,
        delta: _weeklyDelta,
        deltaTooltip: _weeklyDelta == null
            ? null
            : 'مقارنةً بالأسبوع السابق (${_ordersIn(7, offsetDays: 7)} طلبية)',
        onTap: () => context.go(TRoutes.whOrders),
      ),
      SummaryCounter(
        value: formatMoneyWith(_weeklySales, _currency),
        label: 'مبيعات الأسبوع',
        icon: AppIcons.tag,
        onTap: () => context.go(TRoutes.whOrders),
      ),
      SummaryCounter(
        value: '${_activeOffers.length}',
        label: 'عرضاً سارياً',
        icon: AppIcons.tag,
        onTap: () => context.go(TRoutes.whOffers),
      ),
      // المسوّدات عدّادٌ قائم بذاته لا رقمٌ مدموج في «السارية»: حالتهما
      // مختلفة، ودمجُهما يقول للمستودع إن عرضه يراه الصيدلي وهو لا يراه.
      if (drafts.isNotEmpty)
        SummaryCounter(
          value: '${drafts.length}',
          label: 'مسوّدة تنتظر النشر',
          icon: AppIcons.gift,
          onTap: () => context.go(TRoutes.whOffers),
        ),
    ];

    return BoardContent(
      child: ListView(
      padding: EdgeInsets.fromLTRB(
          gutter, AppSpacing.sm, gutter, AppSpacing.x3l),
      children: [
        // ── العدّادات لا تتمدّد بعدد ما فيها ─────────────────────────────
        // كانت `Expanded` لكلٍّ منها، فعدّادان على شاشةٍ عريضة يصيران
        // بطاقتين بعرض ثمانمئة بكسل، في كلٍّ رقمٌ وكلمتان وفراغٌ يملأ
        // الباقي. والبطاقة تتّسع بما فيها لا بما بقي من الشاشة.
        //
        // فتُقسَّم كأن الصفّ ثلاثة دائماً: الثلاثة تملؤه، والاثنان
        // يأخذان ثلثيه ويبقى الثلث فارغاً — وهو فراغٌ بين البطاقات لا
        // داخلها.
        LayoutBuilder(
          builder: (context, constraints) {
            // البلاطةُ تتّسع بما فيها لا بما بقي من الشاشة — لكنّها لا
            // تترك خانةً فارغة أيضاً. كان الصفُّ يُقسَّم على ثلاثٍ دائماً،
            // فعدّادان يأخذان ثلثَيه ويبقى الثلثُ فجوةً لا يملؤها شيء.
            //
            // والآن: يُقسَم على عددها، ويُحَدّ بسقفٍ فلا يصير العدّادان
            // بطاقتين بعرض أربعمئة بكسل برقمٍ وكلمتين.
            const gap = AppSpacing.md;
            const minWidth = 200.0;
            const maxWidth = 300.0;
            final n = counters.length;
            final avail = constraints.maxWidth;

            // كم بلاطةً يسع السطر، ثم كم سطراً نحتاج، ثم نُوزّعها
            // على السطور بالتساوي.
            //
            // بلا التوزيع يملأ السطرُ الأولُ ما يسعه ويهبط الفائضُ
            // وحدَه: خمسةُ عدّاداتٍ على شريطٍ يسع أربعةً تُرى أربعةً
            // ثم واحداً يتيماً إلى جانبه فراغٌ بعرض ثلاثة.
            final fit = ((avail + gap) / (minWidth + gap)).floor();
            final perRow = fit < 1 ? 1 : (fit > n ? n : fit);
            final rows = (n / perRow).ceil();
            final balanced = (n / rows).ceil();

            // يُجبَر الكسرُ إلى أسفل: قسمةٌ تعطي ٢٠٠٫٤ تجعل مجموعَ
            // السطر أعرضَ من مساحته ببُضع كسور، فيهبط آخرُ بلاطةٍ
            // لسببٍ لا يُرى.
            final raw = (avail - gap * (balanced - 1)) / balanced;
            final width = raw.floorToDouble().clamp(minWidth, maxWidth);

            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final c in counters) SizedBox(width: width, child: c),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.xl),

        // ── عمودان على المكتب، عمودٌ على الضيّق ───────────────────────
        // لوحةُ معلوماتٍ تُقرأ بنظرة لا عمودٌ يُمرَّر: «ما ينتظر قرارك»
        // و«ما تستطيع فعله» سؤالان مختلفان، ووضعُهما تحت بعضٍ على شاشةٍ
        // عريضة يُخفي الثاني خلف تمريرٍ ويترك نصفَ الشاشة فارغاً.
        LayoutBuilder(
          builder: (context, box) {
            // العتبةُ تُقاس على عرض لوح المحتوى لا على عرض النافذة:
            // الشريطُ الجانبي يأخذ ٢٢٠ والهوامشُ ٤٨، ونافذةُ ١٤٠٠ على
            // شاشةٍ بتكبير ١٢٥٪ لا تترك للمحتوى إلا تسعمئة. وعتبةُ
            // الألف وأربعين كانت تُبقي اللوحةَ عموداً واحداً على نافذةٍ
            // عريضة فعلاً.
            final wide = box.maxWidth >= 880;
            final orders = _ordersColumn(newOrders);
            final side = _sideColumn(expiring);

            if (!wide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // الطلباتُ أولاً: هي ما ينتظر قراراً، والإجراءاتُ
                  // تبقى متاحةً من الشريط الجانبي على أي حال. وكان
                  // ترتيبُها الأخير يدفن ما جاء المستخدم من أجله تحت
                  // تمريرٍ كامل.
                  orders,
                  const SizedBox(height: AppSpacing.xl),
                  side,
                ],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // المؤشّراتُ والإجراءاتُ في بداية القراءة (يميناً)،
                // والطلباتُ في نهايتها (يساراً) — بطلب صاحب المنتج.
                Expanded(flex: 5, child: side),
                const SizedBox(width: AppSpacing.x2l),
                Expanded(flex: 6, child: orders),
              ],
            );
          },
        ),
      ],
      ),
    );
  }

  /// عمودُ «ما ينتظر قرارك».
  Widget _ordersColumn(List<SupplyOrderSummary> newOrders) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(
          title: 'الطلبات الجديدة',
          trailing: _SeeAllLink(onTap: () => context.go(TRoutes.whOrders)),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (newOrders.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
            child: EmptyState(
              icon: Icons.inbox_outlined,
              message: 'لا طلبات جديدة بانتظار قرارك',
            ),
          )
        else
          for (final order in newOrders.take(6))
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: WhOrderCard(
                order: order,
                onTap: () async {
                  await context.push(TRoutes.whOrderDetail(order.id));
                  if (mounted) await _load(silent: true);
                },
              ),
            ),
      ],
    );
  }

  /// عمودُ التنبيهات وما تستطيع فعله.
  Widget _sideColumn(List<SalesOfferSummary> expiring) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── بانرُ «في سلتك … قيد التجهيز» حُذف ────────────────────────
        // «السلّة» لغةُ صيدلية: الصيدليُّ يملأ سلّةً ويرسلها طلبية.
        // والمستودعُ لا سلّةَ له — عنده طلبياتٌ واردةٌ يُجهّزها. فكان
        // البانرُ يسمّي عملَه باسم عمل غيره.
        //
        // وعددُه نفسه يقوله شريطُ «أين يقف العمل» أدقَّ منه: البانرُ
        // يجمع المؤكَّدةَ وقيدَ التجهيز في رقمٍ واحد، والشريطُ يفصلهما
        // ويزيد المشحونة.

        // تنبيه العروض المقاربة على الانتهاء — يظهر حين يوجد ما ينتهي فعلاً.
        if (expiring.isNotEmpty) ...[
          _ExpiryAlert(
            count: expiring.length,
            onTap: () => context.go(TRoutes.whOffers),
          ),
          const SizedBox(height: AppSpacing.md),
        ],

        // ── المؤشّرات حيث كانت الأزرار ────────────────────────────────
        // مكانٌ كان يحمل ثلاثةَ مداخلَ مكرّرة، فصار يحمل ما لا تقوله
        // شاشةٌ أخرى: كيف تجري الحركةُ، وأين يقف العمل.
        AppSectionHeader(
          title: 'حركة الطلبات',
          appIcon: AppIcons.clock,
          subtitle: _chartSubtitle,
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          child: AppBarChart(
            bars: _dailyBars,
            emptyMessage: 'لا طلباتٍ في هذه المدّة',
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        AppSectionHeader(
          title: 'أين يقف العمل',
          appIcon: AppIcons.clipboardList,
          subtitle: 'الطلبات المفتوحة موزّعةً على مراحلها',
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          child: AppPipelineBar(
            segments: _pipeline(context),
            emptyMessage: 'لا طلباتٍ مفتوحة — كلُّ ما لديك مُغلق',
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // ── ماذا تريد أن تفعل؟ ────────────────────────────────────────
        // كانت زرَّين بعنوانين مجرّدين. والعنوان وحده يكفي من يعرف
        // الشاشة أصلاً، ولا يكفي من يفتحها أول مرّة: «استيراد مخزون من
        // ملف» لا تقول إن الوكيل يقرأ الأعمدة ويُنشئ العروض، ولا تقول
        // ما الفرق بينها وبين «إنشاء عرض».
        AppSectionHeader(title: 'ماذا تريد أن تفعل؟', appIcon: AppIcons.plus),
        const SizedBox(height: AppSpacing.sm),
        _ActionBoard(actions: _actions(context)),
      ],
    );
  }
}

/// إجراءٌ في لوحة الرئيسية — عنوانٌ وشرحٌ وطريق.
class _HomeAction {
  const _HomeAction({
    required this.title,
    required this.description,
    required this.icon,
    required this.onTap,
    this.featured = false,
    this.badge,
  });

  final String title;

  /// سطرٌ يقول ما يجري خلف الزرّ — لا إعادةُ صياغةٍ لعنوانه.
  final String description;

  final AppIcons icon;
  final VoidCallback onTap;

  /// الطريق المقصود من هذه الشاشة.
  ///
  /// تمييزٌ أقوى من [primary]: حدٌّ بلون العلامة وظلٌّ وشارةٌ تقول
  /// «الأسرع». وواحدةٌ فقط تحمله — ولو حملته ثلاث لما ميّز شيئاً.
  ///
  /// والاستيراد هو هي: مستودعٌ جديد أمامه سبعمئة صنفٍ يُدخلها، وإمّا
  /// أن يكتبها واحداً واحداً وإمّا أن يرفع ملفه. والثانية هي المقصودة،
  /// وكانت بطاقةً كبقيّتها لا شيء يدلّ عليها.
  final bool featured;

  /// عددٌ ينتظر قراراً على هذا الطريق («٣ جديد»).
  final String? badge;
}

/// شبكة الإجراءات — ثلاثٌ في الصفّ على المكتب، وواحدة على الضيّق.
class _ActionBoard extends StatelessWidget {
  const _ActionBoard({required this.actions});

  final List<_HomeAction> actions;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // ٢٦٠ أدنى عرضٍ يحتمله سطرا الشرح بلا قطعٍ في كل كلمة.
        // كان ٣٠٠، فداخل العمود الجانبي (٤٥٪ من اللوح) يُعطي عموداً
        // واحداً ببطاقاتٍ عريضةٍ فارغة الوسط.
        final columns = columnsFor(constraints.maxWidth, minTile: 260, max: 3);

        return Column(
          children: [
            for (var i = 0; i < actions.length; i += columns) ...[
              if (i > 0) const SizedBox(height: AppSpacing.md),
              // stretch لا start: البطاقات في الصفّ الواحد تتساوى
              // بأطولها، فلا يبقى أسفل القصيرة فراغٌ يكسر الشبكة.
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = i; j < i + columns; j++) ...[
                      if (j > i) const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: j < actions.length
                            ? _ActionCard(action: actions[j])
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({required this.action});

  final _HomeAction action;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final tk = context.tokens;
    final featured = action.featured;

    // سطحُ العلامة وحدُّها للمميَّزة وحدها — فلا تنافسها بطاقة.
    final primary = featured;

    return Material(
      color: primary ? tk.brandSurface : cs.surface,
      borderRadius: BorderRadius.circular(AppRadius.lg),

      // ── الظلّ للمميَّزة وحدها ──────────────────────────────────────
      // يرفعها عن سطح الشبكة قليلاً، فتُلتقَط بالعين قبل أن تُقرأ.
      // وظلٌّ على الستّ يُلغي معناه.
      elevation: featured ? 3 : 0,
      shadowColor: featured ? cs.primary.withValues(alpha: 0.35) : null,

      child: InkWell(
        onTap: action.onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: primary ? cs.primary.withValues(alpha: 0.6) : cs.outline,
              width: featured ? 2 : (primary ? 1.6 : 1),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // الأيقونة في مربّعٍ ملوّن: تُميّز البطاقة من بعيد، فتُعرَف
              // الشبكة بالشكل قبل أن تُقرأ بالنصّ.
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: featured
                      ? cs.primary
                      : primary
                          ? cs.primary.withValues(alpha: 0.14)
                          : cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                alignment: Alignment.center,
                child: AppIcon(action.icon,
                    size: featured ? 20 : 18,
                    // الأيقونة على سطحٍ مُصمَت في المميَّزة: نقيضُ لونٍ
                    // كامل يُمسَك بالعين من طرف الشاشة.
                    color: featured ? cs.surface : cs.primary),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // ── العنوان والشارة يلتفّان ولا يتقاطعان ──────────
                    // كان `Row` فيه `Flexible`، فالشارةُ تأخذ عرضها كاملاً
                    // ويُقطَع العنوان: «استيراد مخزون م…». والعنوان هو
                    // ما يُقرأ، والشارة زينةٌ تنزل سطراً إن ضاق المكان.
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      children: [
                        Text(action.title, style: context.text.labelLarge),
                        if (action.badge != null)
                          StatusBadge(
                            label: action.badge!,
                            tone: StatusTone.brand,
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      action.description,
                      style: context.text.bodySmall?.copyWith(color: tk.hint),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: AppIcon(AppIcons.chevronForwardRtl,
                    size: 14, color: tk.hint),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// تنبيه العروض المقاربة على الانتهاء (Figma: سطح تحذيري ذهبي).
class _ExpiryAlert extends StatelessWidget {
  const _ExpiryAlert({required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tk = context.tokens;
    return Material(
      color: tk.warningSurface,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Icon(Icons.warning_amber_rounded, size: 22, color: tk.warning),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$count ${count == 1 ? 'عرض يقارب' : 'عروض تقارب'} على الانتهاء',
                      style: context.text.titleSmall?.copyWith(color: tk.warning),
                    ),
                    Text('راجع العروض وجدّد مدتها قبل انتهائها',
                        style:
                            context.text.bodySmall?.copyWith(color: tk.warning)),
                  ],
                ),
              ),
              AppIcon(AppIcons.chevronForwardRtl, size: 16, color: tk.warning),
            ],
          ),
        ),
      ),
    );
  }
}

class _SeeAllLink extends StatelessWidget {
  const _SeeAllLink({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('عرض الكل',
              style: context.text.bodySmall?.copyWith(color: cs.primary)),
          const SizedBox(width: 2),
          AppIcon(AppIcons.chevronForwardRtl, size: 14, color: cs.primary),
        ],
      ),
    );
  }
}

// بطاقة الطلب الوارد (Figma: بطاقة طلب) — مشتركة بين الرئيسية وشاشة
// الطلبات، فالتصميم واحد والسلوك واحد.
class WhOrderCard extends StatelessWidget {
  const WhOrderCard({required this.order, required this.onTap, super.key});

  final SupplyOrderSummary order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final tk = context.tokens;

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('طلب رقم ${order.orderNumber}',
                        style: context.text.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 3),
                    // اسم الصيدلية ومدينتها — المستودع يعرف عملاءه بالاسم.
                    Text('${order.counterpartName} — ${order.counterpartCity}',
                        style: context.text.bodySmall?.copyWith(color: tk.hint),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              StatusBadge(
                  label: order.status.label, tone: whOrderTone(order.status)),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${formatSmartTimestamp(order.createdOn)} · '
            '${order.itemCount} ${order.itemCount == 1 ? 'صنف' : 'أصناف'}',
            style: context.text.labelSmall?.copyWith(color: tk.hint),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              if (order.totalAmount != null)
                Text(formatMoneyWith(order.totalAmount!, order.currency),
                    style: context.priceBrandStyle)
              else
                Text('بانتظار التسعير',
                    style: context.text.bodySmall?.copyWith(color: tk.hint)),
              const Spacer(),
              Text('عرض التفاصيل',
                  style: context.text.bodySmall?.copyWith(color: cs.primary)),
              const SizedBox(width: 2),
              AppIcon(AppIcons.chevronForwardRtl, size: 14, color: cs.primary),
            ],
          ),
        ],
      ),
    );
  }
}
