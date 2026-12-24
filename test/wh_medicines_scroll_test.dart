// «أدويتي»: التمريرُ يجلب، والزرُّ العريض رحل، والفقرةُ معه.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tawrid_app/app/theme/app_theme.dart';
import 'package:tawrid_app/features/wh_medicines/wh_medicines_page.dart';
import 'package:tawrid_app/models/enums.dart';
import 'package:tawrid_app/models/warehouse_medicine_models.dart';
import 'package:tawrid_app/repositories/warehouse_medicine_repository.dart';
import 'package:tawrid_app/shared/ui/ui.dart';

WarehouseMedicine _med(int i) => WarehouseMedicine(
      id: 'm$i',
      catalogItemId: 'c$i',
      brandName: 'صنف $i',
      brandNameArabic: 'صنف $i',
      genericName: 'مادّة $i',
      strength: 500,
      dosageForm: DosageForm.tablet,
      manufacturerName: 'مصنع',
      pricePharmacist: 1000,
      price: 1200,
      pricePublic: 1500,
      effectivePrice: 1200,
      createdOn: DateTime(2026, 12, 25),
    );

class _FakeRepo implements WarehouseMedicineRepository {
  _FakeRepo({this.total = 180});

  final int total;
  final List<int> offsets = [];

  @override
  Future<PagedMedicines> getMinePage({
    String? search,
    String? company,
    int limit = 50,
    int offset = 0,
  }) async {
    offsets.add(offset);
    final end = (offset + limit).clamp(0, total);
    return PagedMedicines(
      items: [for (var i = offset; i < end; i++) _med(i)],
      total: total,
      offset: offset,
    );
  }

  @override
  Future<List<MedicineCompany>> getCompanies() async => const [];

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Future<_FakeRepo> _pump(
  WidgetTester tester, {
  _FakeRepo? repo,
  Size size = const Size(1500, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final r = repo ?? _FakeRepo();
  await tester.pumpWidget(ProviderScope(
    overrides: [warehouseMedicineRepositoryProvider.overrideWithValue(r)],
    child: MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: AppShortcuts(
          sectionCount: 6,
          onGoSection: (_) {},
          child: const WhMedicinesPage(),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return r;
}

void main() {
  testWidgets('الفقرةُ الشارحةُ في الذيل حُذفت', (tester) async {
    await _pump(tester);

    expect(find.textContaining('البحث المقارن'), findsNothing);
    expect(find.textContaining('النشرة الوطنية'), findsNothing);
  });

  testWidgets('الزرُّ العريضُ «عرض N صنفاً إضافياً» رحل', (tester) async {
    await _pump(tester);

    expect(find.textContaining('صنفاً إضافياً'), findsNothing);
    // ولم يبقَ زرُّ تطبيقٍ عريضٌ في الذيل.
    expect(
      find.descendant(
        of: find.byType(Scaffold),
        matching: find.widgetWithText(AppButton, 'عرض'),
      ),
      findsNothing,
    );
  });

  testWidgets('التمريرُ يجلب الصفحةَ التالية', (tester) async {
    final repo = await _pump(tester);
    expect(repo.offsets, [0], reason: 'صفحةٌ أولى عند الفتح');

    // تمريرٌ إلى القاع.
    // الشبكةُ نفسها مُمرِّرٌ خامل (NeverScrollable) داخل قائمة؛
    // فالسحبُ على القائمة لا عليها.
    await tester.drag(find.byType(ListView), const Offset(0, -4000));
    await tester.pumpAndSettle();

    expect(repo.offsets.length, greaterThan(1),
        reason: 'التمريرُ وحده جلب التالية — بلا ضغط');
    expect(repo.offsets[1], 60);
  });

  testWidgets('السلسلةُ تستأنف بعد نموّ القائمة', (tester) async {
    // من بلغ القاعَ ثم نمت القائمةُ تحته يبقى واقفاً بلا حدثِ تمرير،
    // فكانت السلسلةُ تتوقّف ويظهر المخرجُ اليدوي كأنّ التمريرَ معطّل.
    final repo = await _pump(tester);

    await tester.drag(find.byType(ListView), const Offset(0, -20000));
    await tester.pumpAndSettle();

    // ١٨٠ صنفاً على ٦٠ = ثلاثُ صفحات.
    expect(repo.offsets.length, greaterThanOrEqualTo(3));
  });

  testWidgets('بلا باقٍ لا ذيلَ أصلاً', (tester) async {
    await _pump(tester, repo: _FakeRepo(total: 10));

    expect(find.textContaining('تحميل الباقي'), findsNothing);
    expect(find.textContaining('يُحمِّل'), findsNothing);
  });
}
