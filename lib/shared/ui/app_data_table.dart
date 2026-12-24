import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:tawrid_app/app/theme/app_spacing.dart';
import 'package:tawrid_app/app/theme/app_tokens_ext.dart';
import 'package:tawrid_app/core/platform/platform_caps.dart';

import 'app_icon.dart';
import 'app_menu.dart';

/// عمودٌ في [AppDataTable].
class AppTableColumn<T> {
  const AppTableColumn({
    required this.header,
    required this.cell,
    this.sortBy,
    this.flex = 1,
    this.width,
    this.numeric = false,
    this.tooltip,
  });

  final String header;

  /// محتوى الخانة. يُبنى لكل صفٍّ مرئيّ وحده — فالقائمةُ مُمرَّرة
  /// افتراضياً ولا تُبنى الآلافُ دفعةً.
  final Widget Function(BuildContext context, T row) cell;

  /// مفتاحُ الفرز. `null` يعني عموداً لا يُفرَز — ولا يُظهر مؤشّر فرز.
  final Comparable<Object>? Function(T row)? sortBy;

  final int flex;

  /// عرضٌ ثابت يُلغي [flex] — للأعمدة التي يُعرف مداها (حالة، تاريخ).
  final double? width;

  /// يُحاذي المحتوى إلى نهاية القراءة ويستعمل أرقاماً جدولية.
  final bool numeric;

  final String? tooltip;

  bool get sortable => sortBy != null;
}

/// جدولُ بياناتٍ بكثافة سطح مكتب.
///
/// خمسُ شاشاتٍ في هذا التطبيق بياناتُها جدوليةٌ بطبعها — أدويتي
/// والطلبات والعروض والموظّفون وطلبات التسعير — وكانت تُعرَض بطاقاتٍ:
/// اصطلاحُ هاتفٍ وُضع لأن الشاشة لا تتّسع لصفّ. وعلى نافذةٍ عريضة
/// تُقرأ البطاقةُ واحدةً واحدة، ولا تُقارَن، ولا تُفرَز.
///
/// وما يجعله جدولَ سطح مكتب لا شبكةَ خانات:
///   • فرزٌ بالنقر على الترويسة، وتمييزُ الصفّ بمرور الفأرة.
///   • تحديدٌ بالنقر، و`Ctrl` للإضافة، و`Shift` لمدى — وشريطُ إجراءاتٍ
///     جماعية يظهر عند التحديد.
///   • نقرتان تفتحان، والزرُّ الأيمن يفتح قائمةَ سياق.
///   • `↑↓` تتنقّل و`Enter` يفتح و`Ctrl+A` يحدّد الكل.
///   • تمريرٌ افتراضيّ بارتفاع صفٍّ ثابت — فألفا صنفٍ تمرّ بلا تقطيع.
///
/// وتحت [minTableWidth] أو على الهاتف يعود بطاقاتٍ عبر [cardBuilder]،
/// فلا تفترق الشاشة عن نفسها بين مقاسٍ ومقاس.
class AppDataTable<T> extends StatefulWidget {
  const AppDataTable({
    required this.rows,
    required this.columns,
    required this.rowId,
    this.onActivate,
    this.contextMenuItems,
    this.bulkActionsBuilder,
    this.cardBuilder,
    this.cardHeight = 150,
    this.minTableWidth = 760,
    this.rowHeight = 38,
    this.header,
    this.footer,
    this.emptyState,
    this.selectable = true,
    this.scrollController,
    super.key,
  });

  final List<T> rows;
  final List<AppTableColumn<T>> columns;

  /// هويّةُ الصفّ — عليها يقوم التحديد. موضعُ الصفّ لا يصلح: الفرزُ
  /// يُعيد ترتيبها فيقفز التحديد إلى صفوفٍ أخرى.
  final Object Function(T row) rowId;

  /// نقرتان أو `Enter`.
  final void Function(T row)? onActivate;

  /// بنودُ قائمة الزرّ الأيمن للصفّ المضغوط.
  final List<AppMenuItem> Function(T row)? contextMenuItems;

  /// شريطُ الإجراءات الجماعية — يُبنى بالمحدَّد ويظهر فوق الجدول.
  final Widget Function(List<T> selected, VoidCallback clear)?
      bulkActionsBuilder;

  /// شكلُ الصفّ حين تضيق الشاشة. غيابه يُبقي الجدول مهما ضاق.
  final Widget Function(BuildContext context, T row)? cardBuilder;
  final double cardHeight;

  final double minTableWidth;
  final double rowHeight;

  final Widget? header;
  final Widget? footer;
  final Widget? emptyState;

  final bool selectable;
  final ScrollController? scrollController;

  @override
  State<AppDataTable<T>> createState() => _AppDataTableState<T>();
}

class _AppDataTableState<T> extends State<AppDataTable<T>> {
  int? _sortColumn;
  bool _sortAscending = true;

  final Set<Object> _selected = {};

  /// مرساةُ `Shift` — آخرُ صفٍّ حُدِّد بنقرةٍ مجرّدة.
  int? _anchor;

  /// الصفُّ الذي تقف عليه لوحة المفاتيح.
  int _cursor = -1;

  late final FocusNode _focus = FocusNode(debugLabel: 'dataTable');
  ScrollController? _ownScroll;

  ScrollController get _scroll =>
      widget.scrollController ?? (_ownScroll ??= ScrollController());

  @override
  void dispose() {
    _focus.dispose();
    _ownScroll?.dispose();
    super.dispose();
  }

  // ── الفرز ──────────────────────────────────────────────────────────

  List<T> get _visible {
    final col = _sortColumn;
    if (col == null || col >= widget.columns.length) return widget.rows;
    final sortBy = widget.columns[col].sortBy;
    if (sortBy == null) return widget.rows;

    // نسخةٌ لا ترتيبٌ في المكان: القائمة مملوكةٌ للشاشة، وترتيبُها
    // هنا يُغيّر ما تراه الشاشةُ من تحتها.
    final out = [...widget.rows];
    out.sort((a, b) {
      final x = sortBy(a);
      final y = sortBy(b);
      // الفارغُ آخراً دائماً — صاعداً كان الفرزُ أو هابطاً: «بلا سعر»
      // ليس أصغرَ سعرٍ، وإنما غيابُ قيمة.
      if (x == null && y == null) return 0;
      if (x == null) return 1;
      if (y == null) return -1;
      final c = Comparable.compare(x, y);
      return _sortAscending ? c : -c;
    });
    return out;
  }

  void _toggleSort(int index) {
    if (!widget.columns[index].sortable) return;
    setState(() {
      if (_sortColumn == index) {
        _sortAscending = !_sortAscending;
      } else {
        _sortColumn = index;
        _sortAscending = true;
      }
    });
  }

  // ── التحديد ────────────────────────────────────────────────────────

  List<T> _selectedRows(List<T> visible) =>
      visible.where((r) => _selected.contains(widget.rowId(r))).toList();

  void _clearSelection() => setState(() {
        _selected.clear();
        _anchor = null;
      });

  void _onRowTap(int index, List<T> visible) {
    _focus.requestFocus();
    final id = widget.rowId(visible[index]);

    final keys = HardwareKeyboard.instance;
    final ctrl = keys.isControlPressed || keys.isMetaPressed;
    final shift = keys.isShiftPressed;

    setState(() {
      _cursor = index;
      if (!widget.selectable) return;

      if (shift && _anchor != null) {
        final from = _anchor! < index ? _anchor! : index;
        final to = _anchor! < index ? index : _anchor!;
        _selected
          ..clear()
          ..addAll(
            visible.sublist(from, to + 1).map(widget.rowId),
          );
      } else if (ctrl) {
        _selected.contains(id) ? _selected.remove(id) : _selected.add(id);
        _anchor = index;
      } else {
        _selected
          ..clear()
          ..add(id);
        _anchor = index;
      }
    });
  }

  // ── لوحة المفاتيح ──────────────────────────────────────────────────

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final visible = _visible;
    if (visible.isEmpty) return KeyEventResult.ignored;

    final key = event.logicalKey;
    final keys = HardwareKeyboard.instance;

    if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowUp) {
      final next = key == LogicalKeyboardKey.arrowDown
          ? (_cursor + 1).clamp(0, visible.length - 1)
          : (_cursor <= 0 ? 0 : _cursor - 1);
      setState(() {
        _cursor = next;
        if (widget.selectable && !keys.isShiftPressed) {
          _selected
            ..clear()
            ..add(widget.rowId(visible[next]));
          _anchor = next;
        }
      });
      _revealCursor(next);
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (_cursor >= 0 && _cursor < visible.length) {
        widget.onActivate?.call(visible[_cursor]);
        return KeyEventResult.handled;
      }
    }

    if (key == LogicalKeyboardKey.keyA &&
        (keys.isControlPressed || keys.isMetaPressed)) {
      if (!widget.selectable) return KeyEventResult.ignored;
      setState(() => _selected
        ..clear()
        ..addAll(visible.map(widget.rowId)));
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.escape && _selected.isNotEmpty) {
      _clearSelection();
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  /// يُبقي صفَّ المؤشّر داخل المنظور عند التنقّل بالأسهم.
  void _revealCursor(int index) {
    if (!_scroll.hasClients) return;
    final top = index * widget.rowHeight;
    final bottom = top + widget.rowHeight;
    final view = _scroll.position;
    if (top < view.pixels) {
      _scroll.jumpTo(top);
    } else if (bottom > view.pixels + view.viewportDimension) {
      _scroll.jumpTo(
        (bottom - view.viewportDimension).clamp(0.0, view.maxScrollExtent),
      );
    }
  }

  // ── البناء ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final visible = _visible;

    if (visible.isEmpty && widget.emptyState != null) {
      return Column(
        children: [
          if (widget.header != null) widget.header!,
          Expanded(child: widget.emptyState!),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, box) {
        final asCards = widget.cardBuilder != null &&
            (!kIsDesktopPlatform || box.maxWidth < widget.minTableWidth);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.header != null) widget.header!,
            if (widget.bulkActionsBuilder != null && _selected.isNotEmpty)
              widget.bulkActionsBuilder!(
                _selectedRows(visible),
                _clearSelection,
              ),
            Expanded(
              child: asCards
                  ? _buildCards(visible)
                  : _buildTable(context, visible),
            ),
            if (widget.footer != null) widget.footer!,
          ],
        );
      },
    );
  }

  Widget _buildCards(List<T> visible) {
    return ListView.separated(
      controller: _scroll,
      itemCount: visible.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, i) => widget.cardBuilder!(context, visible[i]),
    );
  }

  Widget _buildTable(BuildContext context, List<T> visible) {
    return Focus(
      focusNode: _focus,
      // يأخذ التركيز عند الظهور: المكتبُ يتوقّع أن تُفتح القائمة
      // فيعمل `↓` فوراً بلا نقرةٍ أولى تُعلن «أنا هنا».
      autofocus: true,
      onKeyEvent: _onKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TableHeader<T>(
            columns: widget.columns,
            sortColumn: _sortColumn,
            ascending: _sortAscending,
            onSort: _toggleSort,
            height: widget.rowHeight,
          ),
          Expanded(
            child: Scrollbar(
              controller: _scroll,
              // شريطُ تمريرٍ دائمُ الظهور — المكتبُ يقيس طولَ القائمة
              // بعينه قبل أن يمرّر.
              thumbVisibility: true,
              child: ListView.builder(
                controller: _scroll,
                // ارتفاعٌ ثابت يُمكّن التمرير الافتراضي من القفز بلا
                // قياس: بدونه تُقاس آلافُ الصفوف عند كل إطار.
                itemExtent: widget.rowHeight,
                itemCount: visible.length,
                itemBuilder: (context, i) => _TableRow<T>(
                  row: visible[i],
                  index: i,
                  columns: widget.columns,
                  height: widget.rowHeight,
                  selected: _selected.contains(widget.rowId(visible[i])),
                  cursored: _cursor == i,
                  onTap: () => _onRowTap(i, visible),
                  onActivate: widget.onActivate == null
                      ? null
                      : () => widget.onActivate!(visible[i]),
                  contextMenuItems: widget.contextMenuItems,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── الترويسة ─────────────────────────────────────────────────────────

class _TableHeader<T> extends StatelessWidget {
  const _TableHeader({
    required this.columns,
    required this.sortColumn,
    required this.ascending,
    required this.onSort,
    required this.height,
  });

  final List<AppTableColumn<T>> columns;
  final int? sortColumn;
  final bool ascending;
  final ValueChanged<int> onSort;
  final double height;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final tk = context.tokens;

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: tk.surfaceAlt,
        border: Border(
          top: BorderSide(color: cs.outline),
          bottom: BorderSide(color: tk.outlineStrong),
        ),
      ),
      child: Row(
        children: [
          for (var i = 0; i < columns.length; i++)
            _cell(context, i, columns[i]),
        ],
      ),
    );
  }

  Widget _cell(BuildContext context, int i, AppTableColumn<T> col) {
    final tk = context.tokens;
    final active = sortColumn == i;

    Widget label = Row(
      mainAxisAlignment:
          col.numeric ? MainAxisAlignment.end : MainAxisAlignment.start,
      children: [
        Flexible(
          child: Text(
            col.header,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.labelMedium?.copyWith(
              color: active ? context.colors.primary : tk.hint,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        if (col.sortable) ...[
          const SizedBox(width: 3),
          AppIcon(
            active
                ? (ascending ? AppIcons.chevronUp : AppIcons.chevronDown)
                : AppIcons.chevronDown,
            size: 12,
            color: active
                ? context.colors.primary
                : tk.hint.withValues(alpha: 0.35),
          ),
        ],
      ],
    );

    if (col.sortable) {
      label = Tooltip(
        message: col.tooltip ?? 'فرزٌ بـ${col.header}',
        waitDuration: const Duration(milliseconds: 500),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onSort(i),
            child: label,
          ),
        ),
      );
    }

    final padded = Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm + 2),
      child: Align(
        alignment: col.numeric
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: label,
      ),
    );

    return col.width != null
        ? SizedBox(width: col.width, child: padded)
        : Expanded(flex: col.flex, child: padded);
  }
}

// ── الصفّ ────────────────────────────────────────────────────────────

class _TableRow<T> extends StatefulWidget {
  const _TableRow({
    required this.row,
    required this.index,
    required this.columns,
    required this.height,
    required this.selected,
    required this.cursored,
    required this.onTap,
    this.onActivate,
    this.contextMenuItems,
  });

  final T row;
  final int index;
  final List<AppTableColumn<T>> columns;
  final double height;
  final bool selected;
  final bool cursored;
  final VoidCallback onTap;
  final VoidCallback? onActivate;
  final List<AppMenuItem> Function(T row)? contextMenuItems;

  @override
  State<_TableRow<T>> createState() => _TableRowState<T>();
}

class _TableRowState<T> extends State<_TableRow<T>> {
  bool _hovered = false;

  /// وقتُ آخر ضغطة — عليه يُبنى كشفُ النقرة المزدوجة يدوياً.
  DateTime? _lastTapAt;

  /// نافذةُ النقرة المزدوجة. ويندوز الافتراضيّ نحوُ ٥٠٠ مِلّي.
  static const _doubleTapWindow = Duration(milliseconds: 400);

  /// تحديدٌ فوريّ، وفتحٌ عند الضغطة الثانية القريبة.
  ///
  /// لا يُستعمل `onDoubleTap` من [GestureDetector]: وجودُه يُدخل
  /// المتعرِّفَين في حلبةِ إيماءات، فتُحتجَز حتى الضغطةُ الأولى ريثما
  /// يُحسَم التمييز — نحوَ ثلث ثانية يتأخّر فيها تمييزُ الصفّ تأخّراً
  /// يُحَسّ بالفأرة، ويتغيّر فيها ترتيبُ الأحداث.
  void _handleTapDown() {
    final now = DateTime.now();
    widget.onTap();

    final last = _lastTapAt;
    if (last != null && now.difference(last) <= _doubleTapWindow) {
      _lastTapAt = null;
      widget.onActivate?.call();
    } else {
      _lastTapAt = now;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final tk = context.tokens;

    final Color bg = widget.selected
        ? tk.brandSurface
        : _hovered
            ? tk.brandSurfaceSubtle
            // تخطيطٌ مُخطَّط: الصفُّ الزوجي أفتحُ قليلاً فتُتابَع العينُ
            // سطراً طويلاً عبر الشاشة بلا أن تقفز إلى جاره.
            : widget.index.isEven
                ? Colors.transparent
                : tk.surfaceAlt.withValues(alpha: 0.45);

    Widget row = Container(
      height: widget.height,
      decoration: BoxDecoration(
        color: bg,
        // `BorderDirectional` لا `Border`: «البداية» تتبع اتجاه القراءة،
        // فالخطّ يقع يميناً في RTL ويساراً في LTR بلا حسابٍ يدوي.
        border: BorderDirectional(
          bottom: BorderSide(color: cs.outline.withValues(alpha: 0.6)),
          // مؤشّرُ لوحة المفاتيح خطٌّ في بداية القراءة — يفترق عن
          // التحديد فيُعرف أين تقف اليدُ وأين وقع الاختيار.
          start: BorderSide(
            color: widget.cursored ? cs.primary : Colors.transparent,
            width: 2,
          ),
        ),
      ),
      child: Row(
        children: [
          for (final col in widget.columns)
            _cell(
              col,
              DefaultTextStyle.merge(
                style: context.text.bodySmall ?? const TextStyle(),
                child: col.cell(context, widget.row),
              ),
            ),
        ],
      ),
    );

    row = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _handleTapDown(),
        child: row,
      ),
    );

    final menu = widget.contextMenuItems;
    if (menu == null) return row;

    return AppContextMenu(
      itemsBuilder: () => menu(widget.row),
      child: row,
    );
  }

  Widget _cell(AppTableColumn<T> col, Widget child) {
    final padded = Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm + 2),
      child: Align(
        alignment: col.numeric
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: child,
      ),
    );
    return col.width != null
        ? SizedBox(width: col.width, child: padded)
        : Expanded(flex: col.flex, child: padded);
  }
}

/// شريطُ الإجراءات الجماعية — يظهر فوق الجدول متى وُجد تحديد.
class AppTableBulkBar extends StatelessWidget {
  const AppTableBulkBar({
    required this.count,
    required this.onClear,
    this.actions = const [],
    super.key,
  });

  final int count;
  final VoidCallback onClear;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final tk = context.tokens;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: tk.brandSurface,
        border: Border(bottom: BorderSide(color: cs.outline)),
      ),
      child: Row(
        children: [
          Text(
            'حُدِّد $count',
            style: context.text.labelMedium?.copyWith(color: cs.primary),
          ),
          const SizedBox(width: AppSpacing.md),
          for (final a in actions) ...[
            a,
            const SizedBox(width: AppSpacing.sm),
          ],
          const Spacer(),
          Tooltip(
            message: 'إلغاء التحديد (Esc)',
            child: InkWell(
              onTap: onClear,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: AppIcon(AppIcons.x, size: 14, color: cs.primary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
