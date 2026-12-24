import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tawrid_app/app/theme/app_spacing.dart';
import 'package:tawrid_app/app/theme/app_tokens_ext.dart';
import 'package:tawrid_app/core/network/api_exception.dart';
import 'package:tawrid_app/repositories/warehouse_settings_repository.dart';
import 'package:tawrid_app/shared/ui/ui.dart';
import 'package:tawrid_app/shared/utils/money.dart';
import 'package:tawrid_app/shared/widgets/app_states.dart';

// إعدادات الطلبيات — إعدادان اثنان لا يُحفظ أحدهما دون الآخر.
//
// الحدّ الأدنى إعدادُ **بائع**: يضبطه كلُّ مستودعٍ لنفسه ولا تفرضه
// المنصّةُ ولا الصيدلية. الخادمُ يرفض الطلبيات الأقلَّ منه عند إتمام
// الصيدلي لطلبه، وسلّتُه تعرض له كم ينقص قبل ذلك.
//
// ما تغيّر عن شكلها السابق:
//
// • زرُّ «حفظ» العريضُ في شريطٍ أسفل الشاشة صعد إلى شريط الأوامر،
//   ومعه Ctrl+S. وكان يأخذ عرضَ الشاشة في أسفلها — موضعُ الإبهام في
//   الهاتف، ولا إبهامَ هنا.
//
// • ولم يعد يُضغَط بلا داعٍ: ينام ما لم يتغيّر شيء، وتقول شارةٌ في
//   الشريط إن كان ثمّةَ تغييرٌ لم يُحفظ. كان يُرسل إلى الخادم ولو لم
//   يُلمَس في الشاشة حرف.
//
// • والنصُّ العريض صار عمودين: شرحٌ إلى جانب حقله لا فوقه، فلا
//   يُمرَّر الشرحُ ليُبلَغ الحقل.
class WhOrderSettingsPage extends ConsumerStatefulWidget {
  const WhOrderSettingsPage({super.key});

  @override
  ConsumerState<WhOrderSettingsPage> createState() =>
      _WhOrderSettingsPageState();
}

class _WhOrderSettingsPageState extends ConsumerState<WhOrderSettingsPage> {
  final _controller = TextEditingController();

  /// عملةُ تسعير المستودع — تُحمَّل من إعداداته لا من ثابتِ منصّة، فكلُّ
  /// مبلغٍ في هذه الشاشة (والحدُّ الأدنى نفسه) بها.
  String _currency = 'SYP';

  /// ما جاء من الخادم — به يُعرف إن تغيّر شيء.
  String _savedAmount = '';
  String _savedCurrency = 'SYP';

  bool _loading = true;
  bool _saving = false;
  ApiException? _error;

  bool get _dirty =>
      _controller.text.trim() != _savedAmount || _currency != _savedCurrency;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final settings =
          await ref.read(warehouseSettingsRepositoryProvider).get();
      if (!mounted) return;
      setState(() {
        _currency = settings.pricingCurrency;
        _savedCurrency = settings.pricingCurrency;
        _controller.text = settings.minimumOrderAmount == null
            ? ''
            : formatAmount(
                settings.minimumOrderAmount!,
                settings.pricingCurrency,
              ).replaceAll(',', '');
        _savedAmount = _controller.text.trim();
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

  Future<void> _save() async {
    final raw = _controller.text.trim();
    double? value;
    if (raw.isNotEmpty) {
      // الفاصلةُ عشريةٌ لا تُحذَف — انظر parseDecimalInput.
      value = parseDecimalInput(raw);
      if (value == null || value <= 0) {
        AppToast.error(
          context,
          'أدخل مبلغاً أكبر من صفر، أو اترك الحقل فارغاً لإلغاء الحدّ',
        );
        return;
      }
    }

    setState(() => _saving = true);
    try {
      final saved =
          await ref.read(warehouseSettingsRepositoryProvider).update(
                minimumOrderAmount: value,
                pricingCurrency: _currency,
              );
      if (!mounted) return;
      setState(() {
        _currency = saved.pricingCurrency;
        _savedCurrency = saved.pricingCurrency;
        _savedAmount = _controller.text.trim();
        _saving = false;
      });
      AppToast.success(
        context,
        saved.minimumOrderAmount == null
            ? 'أُلغي الحدّ الأدنى — تُقبل أيُّ قيمة'
            : 'حُفظ الحدّ الأدنى: '
                '${formatMoneyWith(saved.minimumOrderAmount!, saved.pricingCurrency)}',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      AppToast.error(context, ApiException.from(e).message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canSave = _dirty && !_saving && !_loading && _error == null;

    return Scaffold(
      appBar: AppCommandBar(
        crumbs: [
          Crumb('حسابي', onTap: () => Navigator.of(context).maybePop()),
          const Crumb('إعدادات الطلبيات'),
        ],
        showRefresh: true,
        onRefresh: _loading ? null : _load,
        status: _dirty
            ? const StatusBadge(
                label: 'تغييراتٌ لم تُحفظ',
                tone: StatusTone.warning,
              )
            : null,
        actions: [
          AppToolbarButton(
            label: 'حفظ',
            icon: AppIcons.check,
            shortcut: 'Ctrl+S',
            primary: true,
            onPressed: canSave ? _save : null,
            tooltip: _dirty ? null : 'لا تغييرات بعد',
          ),
        ],
      ),
      body: AppScreenIntents(
        onRefresh: _loading ? null : _load,
        onSave: canSave ? _save : null,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const AppDetailSkeleton();
    if (_error != null) return ErrorState.of(_error!, onRetry: _load);

    return BoardContent(
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          context.pageGutter,
          AppSpacing.md,
          context.pageGutter,
          AppSpacing.x3l,
        ),
        children: [
          // الإعدادُ الأخطر أوّلاً: تبديلُ العملة يُعيد تسمية كلِّ سعر.
          _Setting(
            title: 'عملة التسعير',
            // عملةُ التسعير إعدادُ بائعٍ كالحدّ الأدنى. ويرفض الخادمُ
            // تبديلَها ما دام هناك عرضُ بيعٍ فعّال — فأسعارُ «أدويتي»
            // أرقامٌ بلا عملةٍ مخزَّنةٍ معها، وتبديلُها يُعيد تسميتها كلَّها.
            description:
                'عملةُ كلِّ أسعارك: «أدويتي» وعروضُ البيع وعروضُ التسعير '
                'والحدُّ الأدنى.\n\n'
                'لا يمكن تبديلها وعندك عرضُ بيعٍ فعّال — ألغِ العروضَ '
                'الفعّالة أو انتظر انتهاءها، ثم راجع أسعارك بعد التبديل.',
            field: DropdownButtonFormField<String>(
              initialValue: _currency,
              decoration: const InputDecoration(labelText: 'عملة التسعير'),
              // يتمدّد بما أُعطي لا بما يحتاج.
              //
              // بلا هذا يقيس المنسدلُ نفسَه على أطولِ بنوده، فإن ضاق
              // عمودُه عن «دولار أمريكي (USD)» فاض بما نقص — وهو ما
              // كان يقع في عمودٍ من عمودين على شاشةٍ متوسّطة.
              isExpanded: true,
              items: const [
                DropdownMenuItem(
                  value: 'SYP',
                  child: Text('ليرة سورية (SYP)',
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                DropdownMenuItem(
                  value: 'USD',
                  child: Text('دولار أمريكي (USD)',
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ],
              onChanged: _saving
                  ? null
                  : (v) => setState(() => _currency = v ?? _currency),
            ),
          ),

          const SizedBox(height: AppSpacing.xl),

          _Setting(
            title: 'الحدّ الأدنى للطلبية',
            description:
                'أدنى قيمةٍ تقبلها في الطلبية الواحدة من الصيدليات. '
                'ما دونها يُرفض عند إتمام الصيدلي لطلبه، وسلّتُه تقول '
                'له كم ينقصه قبل ذلك.\n\n'
                'اتركه فارغاً لقبول أيِّ قيمة.',
            field: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextField(
                  controller: _controller,
                  label: 'الحدّ الأدنى (${currencySymbol(_currency)})',
                  hint: _currency == 'SYP' ? '100000' : '50',
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: AppSpacing.md),
                _Example(currency: _currency),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// إعدادٌ واحد: شرحُه إلى جانب حقله حين يتّسع، وفوقه حين يضيق.
///
/// كان الشرحُ فقرةً بعرض الشاشة ثم الحقلُ تحتها، فيُمرَّر الشرحُ ليُبلَغ
/// ما يَشرح.
class _Setting extends StatelessWidget {
  const _Setting({
    required this.title,
    required this.description,
    required this.field,
  });

  final String title;
  final String description;
  final Widget field;

  @override
  Widget build(BuildContext context) {
    final tk = context.tokens;

    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: context.text.titleSmall),
        const SizedBox(height: AppSpacing.xs),
        Text(
          description,
          style: context.text.bodySmall?.copyWith(color: tk.hint, height: 1.6),
        ),
      ],
    );

    return AppCard(
      child: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= 640;
          if (!wide) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                text,
                const SizedBox(height: AppSpacing.lg),
                field,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // الشرحُ في بداية القراءة، والحقلُ في نهايتها.
              Expanded(flex: 5, child: text),
              const SizedBox(width: AppSpacing.x2l),
              Expanded(flex: 4, child: field),
            ],
          );
        },
      ),
    );
  }
}

/// مثالٌ محسوبٌ بعملة المستودع — يقول ما يعنيه الرقمُ عملياً.
class _Example extends StatelessWidget {
  const _Example({required this.currency});

  final String currency;

  @override
  Widget build(BuildContext context) {
    final tk = context.tokens;
    final low = currency == 'SYP' ? 60000 : 30;
    final limit = currency == 'SYP' ? 100000 : 50;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: tk.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcon(AppIcons.info, size: 16, color: tk.hint),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'لن تصلك طلبيةٌ بـ${formatMoneyWith(low, currency)} '
              'إن كان حدُّك ${formatMoneyWith(limit, currency)} — '
              'سيُطلب من الصيدلي إضافةُ أصنافٍ لبلوغ الحدّ.',
              style:
                  context.text.labelSmall?.copyWith(color: tk.hint, height: 1.6),
            ),
          ),
        ],
      ),
    );
  }
}
