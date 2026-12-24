import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:tawrid_app/app/theme/app_spacing.dart';
import 'package:tawrid_app/app/theme/app_tokens_ext.dart';

// اختصارات لوحة المفاتيح — المكتبُ يُدار باللوحة، والتطبيق كان خالياً منها.
//
// البنية مُقسَّمة على مُلّاكها:
//   • ما يملكه الهيكل (التنقّل بين الأقسام، الرجوع، الإعدادات، مفتاح
//     الاختصارات) يُعالَج في [AppShortcuts] فوق الشجرة كلّها، فيعمل في كل
//     شاشة بلا أن تعرف الشاشةُ به.
//   • ما تملكه الشاشة (التحديث، تركيز البحث، جديد، تصدير، حفظ) تُعلنه
//     الشاشةُ بـ[AppScreenIntents]، فيسبق معالِجُها معالجَ الهيكل لأن
//     `Actions` تبحث من موضع التركيز صعوداً.
//
// وشاشةٌ لم تُعلن شيئاً لا تنكسر: النيّة تصل إلى الهيكل فلا يجد لها
// معالجاً فيتجاهلها بهدوء.

// ── النوايا ──────────────────────────────────────────────────────────

/// تحديثُ بيانات الشاشة الحالية — `F5`.
class RefreshIntent extends Intent {
  const RefreshIntent();
}

/// نقلُ التركيز إلى حقل بحث الشاشة — `Ctrl+F`.
class FocusSearchIntent extends Intent {
  const FocusSearchIntent();
}

/// إنشاءُ عنصرٍ جديد بحسب الشاشة — `Ctrl+N`.
class NewItemIntent extends Intent {
  const NewItemIntent();
}

/// تصديرٌ أو طباعة — `Ctrl+P`.
class ExportIntent extends Intent {
  const ExportIntent();
}

/// حفظُ النموذج — `Ctrl+S`.
class SaveIntent extends Intent {
  const SaveIntent();
}

/// تحديدُ كلّ صفوف الجدول — `Ctrl+A`.
class SelectAllIntent extends Intent {
  const SelectAllIntent();
}

/// الانتقال إلى قسمٍ بالرقم — `Ctrl+1…9`.
class GoSectionIntent extends Intent {
  const GoSectionIntent(this.index);
  final int index;
}

/// رجوعٌ في تاريخ التنقّل — `Alt+←`.
class NavigateBackIntent extends Intent {
  const NavigateBackIntent();
}

/// إغلاقُ ما هو مفتوح: حوارٌ أو لوحٌ أو بحثٌ نشط — `Esc`.
class DismissOverlayIntent extends Intent {
  const DismissOverlayIntent();
}

/// فتحُ الإعدادات — `Ctrl+,`.
class OpenSettingsIntent extends Intent {
  const OpenSettingsIntent();
}

/// مفتاحُ الاختصارات — `F1`.
class ShowShortcutsIntent extends Intent {
  const ShowShortcutsIntent();
}

// ── جدول الاختصارات ─────────────────────────────────────────────────

/// سطرٌ في مفتاح الاختصارات — يُعرَض للمستخدم ويصف ارتباطاً حقيقياً.
///
/// المصدرُ واحد: [kAppShortcuts] تُبنى منها خريطةُ [Shortcuts] ويُبنى منها
/// المفتاحُ المعروض معاً، فلا يفترق ما يُقال عمّا يعمل.
class AppShortcutSpec {
  const AppShortcutSpec({
    required this.activator,
    required this.label,
    required this.intent,
    this.group = 'عامّ',
  });

  final SingleActivator activator;

  /// وصفُ الفعل بالعربية — كما يظهر في المفتاح وفي تلميحات الأزرار.
  final String label;
  final Intent intent;
  final String group;

  /// نصُّ الاختصار كما يُكتب على لوحة المفاتيح: `Ctrl+F`.
  ///
  /// يُبنى من المُفعِّل نفسه لا من نصٍّ مكتوبٍ بيد — فتغييرُ الارتباط
  /// يُغيّر ما يُعرَض معه.
  String get keyLabel {
    final parts = <String>[
      if (activator.control) 'Ctrl',
      if (activator.alt) 'Alt',
      if (activator.shift) 'Shift',
      _keyName(activator.trigger),
    ];
    return parts.join('+');
  }

  static String _keyName(LogicalKeyboardKey k) => switch (k) {
        LogicalKeyboardKey.arrowLeft => '←',
        LogicalKeyboardKey.arrowRight => '→',
        LogicalKeyboardKey.arrowUp => '↑',
        LogicalKeyboardKey.arrowDown => '↓',
        LogicalKeyboardKey.escape => 'Esc',
        LogicalKeyboardKey.enter => 'Enter',
        LogicalKeyboardKey.comma => ',',
        _ => k.keyLabel,
      };
}

/// كلّ اختصارات التطبيق في مكانٍ واحد.
const List<AppShortcutSpec> kAppShortcuts = [
  AppShortcutSpec(
    activator: SingleActivator(LogicalKeyboardKey.f5),
    label: 'تحديث الشاشة',
    intent: RefreshIntent(),
    group: 'الشاشة',
  ),
  AppShortcutSpec(
    activator: SingleActivator(LogicalKeyboardKey.keyF, control: true),
    label: 'تركيز البحث',
    intent: FocusSearchIntent(),
    group: 'الشاشة',
  ),
  AppShortcutSpec(
    activator: SingleActivator(LogicalKeyboardKey.keyN, control: true),
    label: 'جديد',
    intent: NewItemIntent(),
    group: 'الشاشة',
  ),
  AppShortcutSpec(
    activator: SingleActivator(LogicalKeyboardKey.keyP, control: true),
    label: 'تصدير أو طباعة',
    intent: ExportIntent(),
    group: 'الشاشة',
  ),
  AppShortcutSpec(
    activator: SingleActivator(LogicalKeyboardKey.keyS, control: true),
    label: 'حفظ',
    intent: SaveIntent(),
    group: 'الشاشة',
  ),
  AppShortcutSpec(
    activator: SingleActivator(LogicalKeyboardKey.keyA, control: true),
    label: 'تحديد الكل',
    intent: SelectAllIntent(),
    group: 'الشاشة',
  ),
  AppShortcutSpec(
    activator: SingleActivator(LogicalKeyboardKey.escape),
    label: 'إغلاق الحوار أو إلغاء البحث',
    intent: DismissOverlayIntent(),
    group: 'الشاشة',
  ),
  AppShortcutSpec(
    activator: SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true),
    label: 'رجوع',
    intent: NavigateBackIntent(),
    group: 'التنقّل',
  ),
  AppShortcutSpec(
    activator: SingleActivator(LogicalKeyboardKey.comma, control: true),
    label: 'الإعدادات',
    intent: OpenSettingsIntent(),
    group: 'التنقّل',
  ),
  AppShortcutSpec(
    activator: SingleActivator(LogicalKeyboardKey.f1),
    label: 'مفتاح الاختصارات',
    intent: ShowShortcutsIntent(),
    group: 'التنقّل',
  ),
];

/// أرقامُ الأقسام — `Ctrl+1…9` تُبنى بعدد بنود الشريط الجانبي لا أكثر.
const List<LogicalKeyboardKey> _digitKeys = [
  LogicalKeyboardKey.digit1,
  LogicalKeyboardKey.digit2,
  LogicalKeyboardKey.digit3,
  LogicalKeyboardKey.digit4,
  LogicalKeyboardKey.digit5,
  LogicalKeyboardKey.digit6,
  LogicalKeyboardKey.digit7,
  LogicalKeyboardKey.digit8,
  LogicalKeyboardKey.digit9,
];

/// نصُّ اختصار القسم رقم [index] — لتلميحات الشريط الجانبي.
String sectionShortcutLabel(int index) => 'Ctrl+${index + 1}';

// ── غلافُ الهيكل ────────────────────────────────────────────────────

/// يُركَّب مرّةً فوق الهيكل فيُفعّل كل اختصارات التطبيق.
///
/// ما يملكه الهيكل يُنفَّذ هنا؛ وما تملكه الشاشة يُترك بلا معالجٍ في هذه
/// الطبقة ليلتقطه [AppScreenIntents] أقربَ إلى موضع التركيز.
class AppShortcuts extends StatelessWidget {
  const AppShortcuts({
    required this.child,
    required this.sectionCount,
    required this.onGoSection,
    this.onOpenSettings,
    super.key,
  });

  final Widget child;

  /// عددُ أقسام الشريط الجانبي — يحدّ أرقام `Ctrl+N` فلا تُربط أرقامٌ
  /// لا قسمَ لها.
  final int sectionCount;
  final ValueChanged<int> onGoSection;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final map = <ShortcutActivator, Intent>{
      for (final s in kAppShortcuts) s.activator: s.intent,
      for (var i = 0; i < sectionCount && i < _digitKeys.length; i++)
        SingleActivator(_digitKeys[i], control: true): GoSectionIntent(i),
    };

    return Shortcuts(
      shortcuts: map,
      child: Actions(
        actions: <Type, Action<Intent>>{
          GoSectionIntent: CallbackAction<GoSectionIntent>(
            onInvoke: (intent) {
              onGoSection(intent.index);
              return null;
            },
          ),
          NavigateBackIntent: CallbackAction<NavigateBackIntent>(
            onInvoke: (_) {
              Navigator.of(context).maybePop();
              return null;
            },
          ),
          // `Esc` على مستوى الهيكل يُغلق ما هو مدفوعٌ فوق الشاشة.
          // الشاشةُ التي لها بحثٌ نشط تسبقه بمعالجها الخاص.
          DismissOverlayIntent: CallbackAction<DismissOverlayIntent>(
            onInvoke: (_) {
              Navigator.of(context).maybePop();
              return null;
            },
          ),
          OpenSettingsIntent: CallbackAction<OpenSettingsIntent>(
            onInvoke: (_) {
              onOpenSettings?.call();
              return null;
            },
          ),
          ShowShortcutsIntent: CallbackAction<ShowShortcutsIntent>(
            onInvoke: (_) {
              showAppShortcutsHelp(context);
              return null;
            },
          ),
        },
        child: child,
      ),
    );
  }
}

// ── إعلانُ الشاشة ───────────────────────────────────────────────────

/// تُعلن به الشاشةُ ما تستجيب له من اختصارات — سطرٌ واحد حول جسمها.
///
/// ```dart
/// body: AppScreenIntents(
///   onRefresh: _load,
///   searchFocusNode: _searchFocus,
///   child: _buildBody(),
/// )
/// ```
///
/// ويلفّ جسمَه بـ[FocusScope] لأن `Actions` تبحث من موضع التركيز صعوداً:
/// بلا تركيزٍ داخل الشاشة لا يُعثر على معالِجها.
class AppScreenIntents extends StatefulWidget {
  const AppScreenIntents({
    required this.child,
    this.onRefresh,
    this.onNew,
    this.onExport,
    this.onSave,
    this.onSelectAll,
    this.onDismiss,
    this.searchFocusNode,
    this.autofocus = true,
    super.key,
  });

  final Widget child;
  final VoidCallback? onRefresh;
  final VoidCallback? onNew;
  final VoidCallback? onExport;
  final VoidCallback? onSave;
  final VoidCallback? onSelectAll;

  /// ما يفعله `Esc` داخل هذه الشاشة — إلغاءُ بحثٍ أو إغلاقُ لوح.
  /// حين يكون null يُترك `Esc` للهيكل فيُغلق ما هو مدفوع.
  final VoidCallback? onDismiss;

  /// حقلُ البحث الذي يقفز إليه `Ctrl+F`.
  final FocusNode? searchFocusNode;

  /// يأخذ التركيز عند الدخول فتعمل الاختصارات بلا نقرةٍ أولى.
  final bool autofocus;

  @override
  State<AppScreenIntents> createState() => _AppScreenIntentsState();
}

class _AppScreenIntentsState extends State<AppScreenIntents> {
  late final FocusScopeNode _scope = FocusScopeNode(debugLabel: 'screen');

  /// عقدةٌ تحمل التركيز نيابةً عن الشاشة حين لا يحمله شيءٌ فيها.
  ///
  /// بدونها تُبتلع الاختصارات صامتةً: `Shortcuts` توجّه الضغطة من موضع
  /// التركيز، وشاشةُ قائمةٍ لا حقلَ فيها لا تملك موضعاً — فلا تصل `F5`
  /// إلى معالجها أصلاً. و`skipTraversal` يُبقيها خارج دورة `Tab` فلا
  /// تصير محطّةً فارغة بين الأزرار.
  late final FocusNode _node = FocusNode(
    debugLabel: 'screenIntents',
    skipTraversal: true,
  );

  @override
  void initState() {
    super.initState();
    if (!widget.autofocus) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // لا نخطف تركيزاً أخذه حقلٌ في الشاشة لنفسه.
      if (_scope.hasFocus) return;
      _node.requestFocus();
    });
  }

  @override
  void dispose() {
    _node.dispose();
    _scope.dispose();
    super.dispose();
  }

  /// لا يُسجَّل معالجٌ لنيّةٍ بلا رَدّ — فتمضي إلى الهيكل بدل أن تُبتلع.
  Map<Type, Action<Intent>> _actions() {
    final a = <Type, Action<Intent>>{};

    void bind<T extends Intent>(VoidCallback? cb) {
      if (cb == null) return;
      a[T] = CallbackAction<T>(onInvoke: (_) {
        cb();
        return null;
      });
    }

    bind<RefreshIntent>(widget.onRefresh);
    bind<NewItemIntent>(widget.onNew);
    bind<ExportIntent>(widget.onExport);
    bind<SaveIntent>(widget.onSave);
    bind<SelectAllIntent>(widget.onSelectAll);
    bind<DismissOverlayIntent>(widget.onDismiss);

    // الرجوعُ يقع هنا لا في الهيكل.
    //
    // الهيكلُ يربط Alt+← كذلك، لكن سياقَه يرى الملّاحَ الجذر وحده،
    // والشاشاتُ المدفوعة تعيش في ملّاح فرعِها — فكان الاختصارُ يطرق
    // بابَ الجذر الذي لا شيءَ فوقه فلا يحدث شيء. وهذا السياقُ داخل
    // الشاشة، فيجد ملّاحَها القريب.
    //
    // ولأنّ البحثَ عن الإجراء يصعد من البؤرة، يسبق هذا إجراءَ الهيكل.
    a[NavigateBackIntent] = CallbackAction<NavigateBackIntent>(
      onInvoke: (_) {
        Navigator.of(context).maybePop();
        return null;
      },
    );

    final node = widget.searchFocusNode;
    if (node != null) {
      a[FocusSearchIntent] = CallbackAction<FocusSearchIntent>(
        onInvoke: (_) {
          node.requestFocus();
          return null;
        },
      );
    }
    return a;
  }

  @override
  Widget build(BuildContext context) {
    // الترتيب مقصود: [Actions] فوق العقدة المركَّز عليها، لأن البحث عن
    // المعالِج يصعد من موضع التركيز — ولو كانت تحتها لما وُجدت.
    // الشاشةُ تربط المفاتيحَ بنفسها، ولا تتّكل على الهيكل.
    //
    // الهيكلُ يربطها فوق شجرته، فتبلغ ما في ذُرّيته: شاشاتِ الفروع.
    // أمّا المدفوعُ على الملّاح الجذر — كالملف الشخصي — فيقف إلى جانب
    // الهيكل لا تحته، فلا يبلغه ربطُه، وكانت المفاتيحُ هناك صمّاء.
    //
    // والربطُ هنا لا يُعارض ربطَ الهيكل: المفاتيحُ هي هي، وما يُفسَّر
    // أقربَ إلى البؤرة يسبق. وما لا تعرفه الشاشةُ — كالانتقال إلى
    // قسمٍ برقمه — يصعد إلى الهيكل إن كان فوقها، وإلّا مرّ بلا أثر.
    return Shortcuts(
      shortcuts: {for (final s in kAppShortcuts) s.activator: s.intent},
      child: FocusScope(
        node: _scope,
        child: Actions(
          actions: _actions(),
          child: Focus(focusNode: _node, child: widget.child),
        ),
      ),
    );
  }
}

// ── مفتاح الاختصارات (F1) ───────────────────────────────────────────

/// يعرض كلّ الاختصارات مجموعةً بمجموعة.
Future<void> showAppShortcutsHelp(BuildContext context) {
  final groups = <String, List<AppShortcutSpec>>{};
  for (final s in kAppShortcuts) {
    groups.putIfAbsent(s.group, () => []).add(s);
  }

  return showDialog<void>(
    context: context,
    builder: (ctx) {
      final tk = ctx.tokens;
      return AlertDialog(
        title: const Text('اختصارات لوحة المفاتيح'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final entry in groups.entries) ...[
                  Padding(
                    padding: const EdgeInsets.only(
                      top: AppSpacing.sm,
                      bottom: AppSpacing.xs,
                    ),
                    child: Text(
                      entry.key,
                      style: ctx.text.labelMedium?.copyWith(color: tk.hint),
                    ),
                  ),
                  for (final s in entry.value)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(s.label, style: ctx.text.bodySmall),
                          ),
                          KeyCapLabel(s.keyLabel),
                        ],
                      ),
                    ),
                ],
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.md),
                  child: Text(
                    'الأقسام تُفتح بـCtrl مع رقم القسم في الشريط الجانبي.',
                    style: ctx.text.labelSmall?.copyWith(color: tk.hint),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إغلاق'),
          ),
        ],
      );
    },
  );
}

/// مفتاحٌ مرسوم كزرّ لوحة مفاتيح — يُستعمل في المفتاح وفي التلميحات.
class KeyCapLabel extends StatelessWidget {
  const KeyCapLabel(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final tk = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(
        color: tk.surfaceAlt,
        border: Border.all(color: tk.outlineStrong),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        label,
        // الاختصار لاتينيّ دائماً: تركُه لاتجاه الصفحة يقلب «Ctrl+F».
        textDirection: TextDirection.ltr,
        style: context.text.labelSmall?.copyWith(color: cs.onSurfaceVariant),
      ),
    );
  }
}
