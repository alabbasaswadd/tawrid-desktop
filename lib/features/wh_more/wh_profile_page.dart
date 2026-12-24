import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tawrid_app/app/theme/app_spacing.dart';
import 'package:tawrid_app/app/theme/app_tokens_ext.dart';
import 'package:tawrid_app/core/network/api_client.dart';
import 'package:tawrid_app/core/network/api_endpoints.dart';
import 'package:tawrid_app/core/network/api_exception.dart';
import 'package:tawrid_app/models/geo_models.dart';
import 'package:tawrid_app/models/warehouse_auth_models.dart';
import 'package:tawrid_app/repositories/geo_repository.dart';
import 'package:tawrid_app/repositories/warehouse_profile_repository.dart';
import 'package:tawrid_app/repositories/warehouse_service_area_repository.dart';
import 'package:tawrid_app/shared/ui/ui.dart';
import 'package:tawrid_app/shared/widgets/app_states.dart';

// الملف الشخصي للمستودع: بطاقة بيانات + محرّر مناطق التغطية (قابل للتعديل والحفظ).
class WhProfilePage extends ConsumerStatefulWidget {
  const WhProfilePage({super.key});

  @override
  ConsumerState<WhProfilePage> createState() => _WhProfilePageState();
}

class _WhProfilePageState extends ConsumerState<WhProfilePage> {
  WarehouseMe? _me;
  List<Governorate> _governorates = [];
  final Set<String> _selected = {};
  Set<String> _savedSelection = {};

  bool _loading = true;
  bool _saving = false;
  bool _savingProfile = false;
  ApiException? _error;

  final _phone = TextEditingController();

  /// الهاتفُ كما جاء من الخادم — به يُعرف إن تغيّر.
  String _savedPhone = '';

  /// وضعُ التحرير رحل.
  ///
  /// كان زرُّ «تعديل» في الأعلى يفتح حقلاً واحداً — خطوةٌ زائدة على
  /// سطح المكتب: الحقلُ يُحرَّر مباشرةً، و«حفظ» يستيقظ متى تغيّر شيء
  /// ويبقى نائماً ما لم يتغيّر. فلا يُحفَظ شيءٌ بالخطأ ولا يُطلَب إذنٌ
  /// للكتابة.
  bool get _phoneDirty => _phone.text.trim() != _savedPhone;

  bool get _anyDirty => _phoneDirty || _dirty;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        ref.read(warehouseProfileRepositoryProvider).getMe(),
        ref.read(geoRepositoryProvider).getGovernorates(),
        ref.read(warehouseServiceAreaRepositoryProvider).getMyServiceAreas(),
      ]);
      final me = results[0] as WarehouseMe;
      final govs = results[1] as List<Governorate>;
      final areas = (results[2] as List<String>).toSet();
      setState(() {
        _me = me;
        _phone.text = me.phone;
        _governorates = govs;
        _selected
          ..clear()
          ..addAll(areas);
        _savedSelection = {...areas};
        _savedPhone = _phone.text.trim();
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = ApiException.from(e);
        _loading = false;
      });
    }
  }

  bool get _dirty =>
      _selected.length != _savedSelection.length || !_selected.containsAll(_savedSelection);

  bool? _governorateState(Governorate g) {
    if (g.cities.isEmpty) return false;
    final count = g.cities.where((c) => _selected.contains(c.id)).length;
    if (count == 0) return false;
    if (count == g.cities.length) return true;
    return null;
  }

  void _toggleGovernorate(Governorate g) {
    final current = _governorateState(g);
    setState(() {
      final selectAll = current != true;
      for (final c in g.cities) {
        if (selectAll) {
          _selected.add(c.id);
        } else {
          _selected.remove(c.id);
        }
      }
    });
  }

  void _toggleCity(String cityId, bool value) {
    setState(() {
      if (value) {
        _selected.add(cityId);
      } else {
        _selected.remove(cityId);
      }
    });
  }

  /// يحفظ ما تغيّر وحده — الهاتفَ أو المناطقَ أو كليهما.
  ///
  /// كان زرّان في شريطٍ أسفل الشاشة يظهر أحدُهما ويختفي الآخر بحسب
  /// الوضع، فيُحفَظ نصفُ التغيير ويُنسى نصفُه.
  Future<void> _saveAll() async {
    if (_phoneDirty) await _saveProfile();
    if (!mounted) return;
    if (_dirty) await _save();
  }

  Future<void> _saveProfile() async {
    setState(() => _savingProfile = true);
    try {
      await ref.read(apiClientProvider).patch(
        ApiEndpoints.whUpdateProfile,
        data: {'phone': _phone.text.trim()},
      );
      if (!mounted) return;
      setState(() {
        _savedPhone = _phone.text.trim();
        _savingProfile = false;
      });
      AppToast.success(context, 'حُفظت بيانات الحساب');
    } catch (e) {
      if (mounted) {
        setState(() => _savingProfile = false);
        AppToast.error(context, ApiException.from(e).message);
      }
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(warehouseServiceAreaRepositoryProvider).setServiceAreas(_selected.toList());
      if (!mounted) return;
      setState(() {
        _savedSelection = {..._selected};
        _saving = false;
      });
      AppToast.success(context, 'حُفظت مناطق التغطية');
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        AppToast.error(context, ApiException.from(e).message);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _saving || _savingProfile;

    return Scaffold(
      appBar: AppCommandBar(
        crumbs: [
          Crumb('حسابي', onTap: () => Navigator.of(context).maybePop()),
          const Crumb('الملف الشخصي'),
        ],
        showRefresh: true,
        onRefresh: _loading ? null : _load,
        status: _anyDirty
            ? const StatusBadge(
                label: 'تغييراتٌ لم تُحفظ',
                tone: StatusTone.warning,
              )
            : null,
        actions: [
          AppToolbarButton(
            label: 'حفظ التغييرات',
            icon: AppIcons.check,
            shortcut: 'Ctrl+S',
            primary: true,
            // نائمٌ ما لم يتغيّر شيء — فلا يُحفَظ بالخطأ، ويقول
            // تلميحُه لماذا لا يستجيب.
            onPressed: (_anyDirty && !busy && !_loading) ? _saveAll : null,
            tooltip: _anyDirty ? null : 'لا تغييرات بعد',
          ),
        ],
      ),
      body: AppScreenIntents(
        onRefresh: _loading ? null : _load,
        onSave: (_anyDirty && !busy && !_loading) ? _saveAll : null,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const AppDetailSkeleton();
    if (_error != null) return ErrorState.of(_error!, onRetry: _load);

    final me = _me!;

    return BoardContent(
      child: LayoutBuilder(
        builder: (context, box) {
          // عمودان حين يتّسع: بيانات الحساب قصيرة، ومناطقُ التغطية
          // قائمةٌ طويلة بمحافظاتها ومدنها. ووضعُهما تحت بعضٍ على شاشةٍ
          // عريضة يترك نصفَ العرض فارغاً ويُطيل التمرير بلا داعٍ.
          final wide = box.maxWidth >= 980;
          final account = _accountColumn(me);
          final areas = _areasColumn();

          final content = wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: account),
                    const SizedBox(width: AppSpacing.x2l),
                    // المناطقُ أوسع: هي الأطول والأكثر تفاعلاً.
                    Expanded(flex: 6, child: areas),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    account,
                    const SizedBox(height: AppSpacing.xl),
                    areas,
                  ],
                );

          return ListView(
            padding: EdgeInsets.fromLTRB(context.pageGutter, AppSpacing.md,
                context.pageGutter, AppSpacing.x3l),
            children: [
              _ProfileHeader(me: me),
              const SizedBox(height: AppSpacing.lg),
              content,
            ],
          );
        },
      ),
    );
  }

  /// عمودُ بيانات الحساب — ما يُحرَّر وما لا يُحرَّر.
  Widget _accountColumn(WarehouseMe me) {
    final cs = context.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppSectionHeader(
          title: 'بيانات الحساب',
          icon: Icons.edit_outlined,
          subtitle: 'الهاتف وحده قابلٌ للتعديل',
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          child: AppTextField(
            controller: _phone,
            label: 'رقم الهاتف',
            hint: '09xxxxxxxx',
            keyboardType: TextInputType.phone,
            // يُحرَّر مباشرةً — لا زرَّ «تعديل» قبله.
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        const AppSectionHeader(
          title: 'بياناتٌ لا تُعدَّل',
          subtitle: 'تُضبَط عند التسجيل أو من إدارة المنصّة',
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          child: Column(
            children: [
              _ReadOnlyField(label: 'اسم المستودع', value: me.warehouseName),
              Divider(height: 1, color: cs.outline),
              _ReadOnlyField(label: 'رمز المستودع', value: me.warehouseCode),
              Divider(height: 1, color: cs.outline),
              _ReadOnlyField(label: 'البريد الإلكتروني', value: me.email),
              Divider(height: 1, color: cs.outline),
              _ReadOnlyField(label: 'المحافظة', value: me.governorate),
              Divider(height: 1, color: cs.outline),
              _ReadOnlyField(label: 'المدينة', value: me.city),
            ],
          ),
        ),
      ],
    );
  }

  /// عمودُ مناطق التغطية.
  Widget _areasColumn() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(
          title: 'مناطق التغطية',
          icon: Icons.map_outlined,
          subtitle: 'المحافظات والمدن التي يوصّل إليها مستودعك',
          trailing: Text(
            '${_selected.length} مدينة',
            style: context.text.bodySmall?.copyWith(
              color: _dirty ? context.tokens.warning : context.tokens.hint,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (_governorates.isEmpty)
          const EmptyState(
              message: 'لا توجد محافظات متاحة حالياً', icon: Icons.map_outlined)
        else
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < _governorates.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _GovernorateTile(
                    governorate: _governorates[i],
                    selected: _selected,
                    triState: _governorateState(_governorates[i]),
                    onToggleGovernorate: () =>
                        _toggleGovernorate(_governorates[i]),
                    onToggleCity: _toggleCity,
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.me});
  final WarehouseMe me;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final location = [me.governorate, me.city].where((e) => e.isNotEmpty).join(' - ');
    final gradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [cs.primary, Color.lerp(cs.primary, Colors.black, 0.28)!],
    );
    final onHero = Colors.white;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(gradient: gradient, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.warehouse_outlined, color: onHero, size: 28),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(me.warehouseName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleLarge?.copyWith(color: onHero)),
                    const SizedBox(height: 2),
                    Text('رمز: ${me.warehouseCode}${location.isNotEmpty ? ' · $location' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall?.copyWith(color: onHero.withValues(alpha: 0.85))),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                _InfoRow(icon: Icons.person_outline, text: '${me.firstName} ${me.lastName} (${me.userName})'),
                _InfoRow(icon: Icons.badge_outlined, text: me.role.label),
                if (me.phone.isNotEmpty) _InfoRow(icon: Icons.phone_outlined, text: me.phone),
                if (me.email.isNotEmpty) _InfoRow(icon: Icons.email_outlined, text: me.email),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.white.withValues(alpha: 0.9)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.bodyMedium?.copyWith(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

class _ReadOnlyField extends StatelessWidget {
  const _ReadOnlyField({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final tk = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: context.text.bodySmall?.copyWith(color: tk.hint)),
          ),
          Text(value.isNotEmpty ? value : '—', style: context.text.bodyMedium),
        ],
      ),
    );
  }
}

class _GovernorateTile extends StatelessWidget {
  const _GovernorateTile({
    required this.governorate,
    required this.selected,
    required this.triState,
    required this.onToggleGovernorate,
    required this.onToggleCity,
  });

  final Governorate governorate;
  final Set<String> selected;
  final bool? triState;
  final VoidCallback onToggleGovernorate;
  final void Function(String cityId, bool value) onToggleCity;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final selectedCount = governorate.cities.where((c) => selected.contains(c.id)).length;
    // مادّةٌ شفّافة بين البطاقة والبلاطة.
    //
    // `AppCard` سطحٌ مرسوم بـ`DecoratedBox`، و`ExpansionTile` ترسم
    // خلفيّتَها وأثرَ لمسها على أقرب `Material` فوقها — أي فوق سطح
    // البطاقة، فتختفي تحته. والمادّةُ الشفّافة تُنزل الرسمَ داخلها.
    return Material(
      type: MaterialType.transparency,
      child: ExpansionTile(
      leading: Checkbox(
        tristate: true,
        value: triState,
        activeColor: cs.primary,
        onChanged: (_) => onToggleGovernorate(),
      ),
      title: Text(governorate.name, style: context.text.titleSmall),
      subtitle: Text('$selectedCount من ${governorate.cities.length} مدينة محدَّدة',
          style: context.text.bodySmall),
      childrenPadding: const EdgeInsets.only(right: AppSpacing.md),
      children: governorate.cities
          .map((c) => CheckboxListTile(
                value: selected.contains(c.id),
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: cs.primary,
                dense: true,
                title: Text(c.name, style: context.text.bodyMedium),
                onChanged: (v) => onToggleCity(c.id, v ?? false),
              ))
          .toList(),
      ),
    );
  }
}
