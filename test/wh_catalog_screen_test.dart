// الكتالوج العام بعد ترحيله (المرحلة ٤).
//
// يبقى شبكةَ بطاقاتٍ عمداً — الكتالوج بصريٌّ يُمسح بالعين — وما تغيّر
// هو الهيكل: شريطُ أوامر، و`Ctrl+F` يقفز إلى البحث، و`F5` يُعيد الجلب.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tawrid_app/app/theme/app_theme.dart';
import 'package:tawrid_app/features/wh_medicines/wh_medicine_catalog_page.dart';
import 'package:tawrid_app/models/enums.dart';
import 'package:tawrid_app/models/medicine_catalog_models.dart';
import 'package:tawrid_app/models/warehouse_medicine_models.dart';
import 'package:tawrid_app/repositories/medicine_catalog_repository.dart';
import 'package:tawrid_app/repositories/warehouse_medicine_repository.dart';
import 'package:tawrid_app/shared/ui/ui.dart';

MedicineCatalogItem _item(String id, String name) => MedicineCatalogItem(
      id: id,
      sakoCode: 'SK-$id',
      genericName: 'أموكسيسيلين',
      brandName: name,
      brandNameArabic: name,
      foreignName: name,
      strength: 500,
      barcode: '62900000$id',
      dosageForm: DosageForm.tablet,
      manufacturerName: 'الفارابي',
      pricePharmacist: 9000,
      pricePublic: 12000,
      currency: 'SYP',
    );

class _FakeCatalog implements MedicineCatalogRepository {
  int searches = 0;

  @override
  Future<List<MedicineCatalogItem>> search({
    String? name,
    String? manufacturer,
    int limit = 30,
    int offset = 0,
  }) async {
    searches++;
    if (offset > 0) return const [];
    return [_item('1', 'أموكسيل'), _item('2', 'سيفاكلور')];
  }

  @override
  Future<List<String>> getManufacturers() async => const ['الفارابي', 'تاميكو'];

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

class _FakeMine implements WarehouseMedicineRepository {
  @override
  Future<List<WarehouseMedicine>> getMine({
    String? search,
    int limit = 50,
    int offset = 0,
    String? company,
  }) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

Future<void> _pump(
  WidgetTester tester, {
  _FakeCatalog? catalog,
  Size size = const Size(1400, 820),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      medicineCatalogRepositoryProvider
          .overrideWithValue(catalog ?? _FakeCatalog()),
      warehouseMedicineRepositoryProvider.overrideWithValue(_FakeMine()),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: AppShortcuts(
          sectionCount: 6,
          onGoSection: (_) {},
          child: const WhMedicineCatalogPage(),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('شريطُ أوامرٍ بمسارٍ لا شريطَ هاتف', (tester) async {
    await _pump(tester);

    expect(find.byType(AppCommandBar), findsOneWidget);
    expect(find.byType(InnerTopBar), findsNothing);
    // اسمُ الشاشة ظاهر، والمحطّةُ السابقة زرُّ رجوعٍ يحملها في تلميحه.
    expect(find.text('الكتالوج العام'), findsOneWidget);
    expect(find.text('أدويتي'), findsNothing);
    expect(
      find.byWidgetPredicate((w) =>
          w is Tooltip && (w.message ?? '').contains('رجوع إلى أدويتي')),
      findsOneWidget,
    );
  });

  testWidgets('يبقى شبكةَ بطاقاتٍ — لا جدول', (tester) async {
    await _pump(tester);

    expect(find.text('أموكسيل'), findsOneWidget);
    expect(find.text('سيفاكلور'), findsOneWidget);
    // قرارٌ مقصود: الكتالوج بصريّ، فلا يُحوَّل جدولاً.
    expect(find.byType(AppDataTable<MedicineCatalogItem>), findsNothing);
  });

  testWidgets('زرُّ الكاميرا مرفوعٌ عن سطح المكتب', (tester) async {
    await _pump(tester);

    expect(
      find.byWidgetPredicate(
          (w) => w is AppIcon && w.icon == AppIcons.scanBarcode),
      findsNothing,
    );
  });

  testWidgets('Ctrl+F يقفز إلى البحث', (tester) async {
    await _pump(tester);

    final field = find.descendant(
      of: find.byType(AppSearchBar),
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(field).focusNode?.hasFocus, isFalse);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
    await tester.pumpAndSettle();

    expect(tester.widget<TextField>(field).focusNode?.hasFocus, isTrue);
  });

  testWidgets('F5 يُعيد البحث', (tester) async {
    final repo = _FakeCatalog();
    await _pump(tester, catalog: repo);
    final before = repo.searches;

    await tester.sendKeyEvent(LogicalKeyboardKey.f5);
    await tester.pumpAndSettle();

    expect(repo.searches, greaterThan(before));
  });
}
