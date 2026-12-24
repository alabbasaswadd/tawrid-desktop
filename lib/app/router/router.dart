import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tawrid_app/app/router/routes.dart';
import 'package:tawrid_app/app/shell/ph_shell.dart';
import 'package:tawrid_app/app/shell/wh_shell.dart';
import 'package:tawrid_app/core/session/pharmacy_session.dart';
import 'package:tawrid_app/core/session/session_state.dart';
import 'package:tawrid_app/core/session/warehouse_session.dart';
import 'package:tawrid_app/features/auth/account_status_page.dart';
import 'package:tawrid_app/features/auth/login_page.dart';
import 'package:tawrid_app/features/dev_gallery/design_gallery_page.dart';
import 'package:tawrid_app/features/ph_cart/ph_cart_page.dart';
import 'package:tawrid_app/features/notifications/notification_settings_page.dart';
import 'package:tawrid_app/features/notifications/notifications_page.dart';
import 'package:tawrid_app/features/auth/register_page.dart';
import 'package:tawrid_app/features/ph_home/ph_home_page.dart';
import 'package:tawrid_app/features/ph_listings/ph_create_listing_page.dart';
import 'package:tawrid_app/features/ph_listings/ph_listing_detail_page.dart';
import 'package:tawrid_app/features/ph_listings/ph_listings_browse_page.dart';
import 'package:tawrid_app/features/ph_listings/ph_my_listings_page.dart';
import 'package:tawrid_app/features/auth/force_password_change_page.dart';
import 'package:tawrid_app/features/ph_medicines/ph_import_medicines_page.dart';
import 'package:tawrid_app/features/ph_medicines/ph_medicine_search_page.dart';
import 'package:tawrid_app/features/ph_medicines/ph_warehouse_catalog_page.dart';
import 'package:tawrid_app/features/ph_medicines/ph_price_search_page.dart';
import 'package:tawrid_app/features/ph_more/ph_more_page.dart';
import 'package:tawrid_app/features/ph_reports/ph_reports_page.dart';
import 'package:tawrid_app/features/ph_reports/ph_tender_reports_page.dart';
import 'package:tawrid_app/features/ph_more/ph_profile_page.dart';
import 'package:tawrid_app/features/ph_offers/ph_offer_detail_page.dart';
import 'package:tawrid_app/features/ph_offers/ph_offers_page.dart';
import 'package:tawrid_app/features/ph_orders/ph_order_detail_page.dart';
import 'package:tawrid_app/features/ph_orders/ph_orders_page.dart';
import 'package:tawrid_app/features/ph_tenders/ph_compare_quotations_page.dart';
import 'package:tawrid_app/features/ph_tenders/ph_create_tender_page.dart';
import 'package:tawrid_app/features/ph_tenders/ph_tenders_page.dart';
import 'package:tawrid_app/features/ph_warehouses/ph_warehouse_profile_page.dart';
import 'package:tawrid_app/features/ph_warehouses/ph_warehouses_page.dart';
import 'package:tawrid_app/features/splash/splash_page.dart';
import 'package:tawrid_app/features/wh_auth/wh_login_page.dart';
import 'package:tawrid_app/features/wh_auth/wh_register_page.dart';
import 'package:tawrid_app/features/wh_auth/wh_service_areas_page.dart';
import 'package:tawrid_app/features/wh_home/wh_home_page.dart';
import 'package:tawrid_app/features/wh_medicines/wh_import_inventory_page.dart';
import 'package:tawrid_app/features/wh_medicines/wh_medicine_catalog_page.dart';
import 'package:tawrid_app/features/wh_medicines/wh_medicines_page.dart';
import 'package:tawrid_app/features/wh_more/wh_more_page.dart';
import 'package:tawrid_app/features/wh_more/wh_order_settings_page.dart';
import 'package:tawrid_app/features/wh_more/wh_profile_page.dart';
import 'package:tawrid_app/features/wh_offers/wh_create_offer_page.dart';
import 'package:tawrid_app/features/wh_offers/wh_offer_detail_page.dart';
import 'package:tawrid_app/features/wh_offers/wh_offers_page.dart';
import 'package:tawrid_app/features/wh_orders/wh_order_detail_page.dart';
import 'package:tawrid_app/features/wh_orders/wh_orders_page.dart';
import 'package:tawrid_app/features/conversations/conversation_chat_page.dart';
import 'package:tawrid_app/features/conversations/conversations_page.dart';
import 'package:tawrid_app/features/wh_announcements/wh_announcements_page.dart';
import 'package:tawrid_app/features/wh_tenders/wh_submit_tender_offer_page.dart';
import 'package:tawrid_app/features/wh_tenders/wh_tenders_page.dart';
import 'package:tawrid_app/features/wh_users/wh_users_page.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref) {
    ref.listen(pharmacySessionProvider, (_, _) => notifyListeners());
    ref.listen(warehouseSessionProvider, (_, _) => notifyListeners());
  }
}

final _refreshNotifierProvider = Provider<_RouterRefreshNotifier>(
  (ref) => _RouterRefreshNotifier(ref),
);

/// هل يدعم هذا البناء واجهة الصيدلية؟
///
/// معطَّلٌ على ويندوز بطلب صاحب المنتج: تطبيق سطح المكتب للمستودع
/// وحده، وواجهة الصيدلية تبقى للهاتف.
///
/// ولا تُحذَف شاشاتها: المشروع واحد يُبنى لمنصّتين، وحذفُ نصفه من
/// أجل إحداهما يُلزم بإعادة كتابته للأخرى. فيُمنع الوصول إليها
/// ويُحوَّل داخلُها إلى دخول المستودع — والعودة تبديلُ هذا الثابت.
const bool kPharmacyEnabled = !_isDesktopOnlyWarehouse;

// ثابتٌ وسيط ليبقى `kPharmacyEnabled` قابلاً للقراءة في سطرٍ واحد.
const bool _isDesktopOnlyWarehouse = true;

/// أين يذهب من لا جلسة له — ومن طلب شاشةً ممنوعة.
const String _defaultLogin =
    kPharmacyEnabled ? TRoutes.phLogin : TRoutes.whLogin;

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ref.watch(_refreshNotifierProvider);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: TRoutes.splash,
    refreshListenable: refresh,
    redirect: (context, state) {
      final phAsync = ref.read(pharmacySessionProvider);
      final whAsync = ref.read(warehouseSessionProvider);
      final loc = state.matchedLocation;

      if (phAsync.isLoading || whAsync.isLoading) {
        return loc == TRoutes.splash ? null : TRoutes.splash;
      }

      final phAuth = switch (phAsync) {
        AsyncData(:final value) => value is SessionAuthenticated,
        _ => false,
      };
      final whAuth = switch (whAsync) {
        AsyncData(:final value) => value is WarehouseSessionAuthenticated,
        _ => false,
      };

      // حساب غير مقبول بعد (قيد المراجعة/مرفوض) → شاشة حالة الحساب تحجب كل شيء.
      final phState = phAsync.value;
      final whState = whAsync.value;
      final phBlocked =
          phState is SessionAuthenticated &&
          phState.accountStatus != AccountStatus.approved;
      final whBlocked =
          whState is WarehouseSessionAuthenticated &&
          whState.accountStatus != AccountStatus.approved;
      if (phBlocked || whBlocked) {
        return loc == TRoutes.accountStatus ? null : TRoutes.accountStatus;
      }
      if (loc == TRoutes.accountStatus) {
        if (whAuth) return TRoutes.whHome;
        if (kPharmacyEnabled && phAuth) return TRoutes.phHome;
        return _defaultLogin;
      }

      // كلمة المرور ما زالت الافتراضية → لا شيء إلا شاشة تغييرها. الخادم
      // يرفض بقية المسارات على أي حال، فالحجب هنا يجنّب المستخدم شاشاتٍ
      // فارغةً ورسائلَ رفضٍ متكرّرة.
      final phMustChange =
          phState is SessionAuthenticated && phState.mustChangePassword;
      final whMustChange =
          whState is WarehouseSessionAuthenticated &&
          whState.mustChangePassword;
      if (phMustChange || whMustChange) {
        return loc == TRoutes.forcePasswordChange
            ? null
            : TRoutes.forcePasswordChange;
      }
      if (loc == TRoutes.forcePasswordChange) {
        if (whAuth) return TRoutes.whHome;
        if (kPharmacyEnabled && phAuth) return TRoutes.phHome;
        return _defaultLogin;
      }

      if (loc == TRoutes.splash) {
        // المستودع أولاً: هو صاحب هذا البناء، وجلسةُ صيدليةٍ قديمة
        // محفوظةٍ على الجهاز لا تصحّ وجهةً هنا.
        if (whAuth) return TRoutes.whHome;
        if (kPharmacyEnabled && phAuth) return TRoutes.phHome;
        return _defaultLogin;
      }

      // ── شاشات الصيدلية ممنوعةٌ في بناء المستودع ─────────────────────
      // دخولُها وتسجيلُها معاً: من فتحها برابطٍ محفوظ يُساق إلى دخول
      // المستودع بدل شاشةٍ لا تُفيده.
      if (!kPharmacyEnabled &&
          (loc == TRoutes.phLogin || loc == TRoutes.phRegister)) {
        return TRoutes.whLogin;
      }

      if (loc == TRoutes.phLogin || loc == TRoutes.phRegister) {
        if (phAuth) return TRoutes.phHome;
      }

      if (loc == TRoutes.whLogin || loc == TRoutes.whRegister) {
        if (whAuth) return TRoutes.whHome;
      }

      const phRoutes = {
        TRoutes.phHome,
        TRoutes.phOrders,
        TRoutes.phTenders,
        TRoutes.phOffers,
        TRoutes.phMore,
        TRoutes.phListings,
        TRoutes.phMyListings,
        TRoutes.phListingCreate,
        TRoutes.phMedicineSearch,
        TRoutes.phImportMedicines,
        TRoutes.phWarehouseCatalog,
        TRoutes.phPriceSearch,
        TRoutes.phCart,
        TRoutes.phNotifications,
        TRoutes.phNotificationSettings,
        TRoutes.phWarehouses,
        TRoutes.phProfile,
        TRoutes.phReports,
        TRoutes.phTenderReports,
        TRoutes.phConversations,
      };
      // المسارات ذات المعرّف لا تدخل المجموعة الثابتة أعلاه، فتُفحص بالنمط.
      final isPhDetailRoute =
          (loc.startsWith('/warehouses/') ||
              loc.startsWith('/offers/') ||
              loc.startsWith('/orders/') ||
              loc.startsWith('/tenders/')) &&
          loc.split('/').length == 3;
      final isPhListingRoute = loc.startsWith('/listings/');
      final isPhConversationRoute = loc.startsWith('/conversations/');
      final isPharmacyScreen = phRoutes.contains(loc) ||
          isPhDetailRoute ||
          isPhListingRoute ||
          isPhConversationRoute;

      if (isPharmacyScreen && (!kPharmacyEnabled || !phAuth)) {
        return _defaultLogin;
      }

      const whRoutes = {
        TRoutes.whHome,
        TRoutes.whOrders,
        TRoutes.whTenders,
        TRoutes.whOffers,
        TRoutes.whMore,
        TRoutes.whListings,
        TRoutes.whServiceAreas,
        TRoutes.whMedicines,
        TRoutes.whImportInventory,
        TRoutes.whMedicineCatalog,
        TRoutes.whCreateOffer,
        TRoutes.whProfile,
        TRoutes.whUsers,
        TRoutes.whOrderSettings,
        TRoutes.whNotifications,
        TRoutes.whNotificationSettings,
        TRoutes.whConversations,
      };
      final isSubmitOfferRoute =
          loc.startsWith('/wh/tenders/') && loc.endsWith('/submit-offer');
      // تفاصيل الطلب الوارد: /wh/orders/{id}
      final isWhOrderDetail =
          loc.startsWith('/wh/orders/') && loc.split('/').length == 4;
      // تفاصيل عرض البيع: /wh/offers/{id}
      final isWhOfferDetail =
          loc.startsWith('/wh/offers/') && loc.split('/').length == 4;
      if ((whRoutes.contains(loc) ||
              isSubmitOfferRoute ||
              isWhOrderDetail ||
              isWhOfferDetail) &&
          !whAuth) {
        return TRoutes.whLogin;
      }

      return null;
    },
    routes: [
      GoRoute(path: TRoutes.splash, builder: (_, _) => const SplashPage()),
      GoRoute(path: TRoutes.phLogin, builder: (_, _) => const PhLoginPage()),
      GoRoute(
        path: TRoutes.phRegister,
        builder: (_, _) => const PhRegisterPage(),
      ),
      GoRoute(path: TRoutes.whLogin, builder: (_, _) => const WhLoginPage()),
      GoRoute(
        path: TRoutes.whRegister,
        builder: (_, _) => const WhRegisterPage(),
      ),

      // معرض نظام التصميم — معاينة المكوّنات أثناء التطوير.
      GoRoute(
        path: TRoutes.devGallery,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const DesignGalleryPage(),
      ),

      // حالة الحساب — قيد المراجعة أو مرفوض (الراوتر يوجّه إليها تلقائياً).
      GoRoute(
        path: TRoutes.accountStatus,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const AccountStatusPage(),
      ),

      // الإشعارات — نفس الشاشة للجهتين، و`isWarehouse` يحدّد الصندوق
      // (وبادئة المسار هي ما يجعل الـinterceptor يرسل التوكن الصحيح).
      GoRoute(
        path: TRoutes.phNotifications,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const NotificationsPage(isWarehouse: false),
      ),
      GoRoute(
        path: TRoutes.phNotificationSettings,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const NotificationSettingsPage(isWarehouse: false),
      ),
      GoRoute(
        path: TRoutes.whNotifications,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const NotificationsPage(isWarehouse: true),
      ),
      GoRoute(
        path: TRoutes.whNotificationSettings,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const NotificationSettingsPage(isWarehouse: true),
      ),

      // صيدلي إلى صيدلي: تصفح + إعلاناتي + إنشاء + تفاصيل + محادثة
      // الترتيب مهم: «create» قبل النمط «:listingId» لمنع التقاطه كمعرّف.
      GoRoute(
        path: TRoutes.phListings,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const PhListingsBrowsePage(),
      ),
      GoRoute(
        path: TRoutes.phMyListings,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const PhMyListingsPage(),
      ),
      GoRoute(
        path: TRoutes.phListingCreate,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const PhCreateListingPage(),
      ),
      GoRoute(
        path: TRoutes.phListingDetailPattern,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) =>
            PhListingDetailPage(listingId: state.pathParameters['listingId']!),
      ),

      // Warehouse listings — top-level, pushes over the shell (no nav bar)
      GoRoute(
        path: TRoutes.whListings,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const _PlaceholderPage(title: 'إعلانات المستودع'),
      ),

      // أدوية المستودع (بلا ربط مخزون) + اختيار من الكاتالوج العام
      GoRoute(
        path: TRoutes.whMedicineCatalog,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const WhMedicineCatalogPage(),
      ),

      // استيراد مخزون المستودع من Excel أو PDF (قريباً)
      GoRoute(
        path: TRoutes.whImportInventory,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const WhImportInventoryPage(),
      ),

      // إنشاء عرض بيع — الأصناف تُختار من أدوية المستودع فقط
      GoRoute(
        path: TRoutes.whCreateOffer,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const WhCreateOfferPage(),
      ),

      // التقدّم بعرض سعر على طلب تسعير مفتوح (من بطاقة الطلب في الصفحة الرئيسية)
      GoRoute(
        path: TRoutes.whSubmitTenderOfferPattern,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) => WhSubmitTenderOfferPage(
          tenderId: state.pathParameters['tenderId']!,
        ),
      ),

      // مناطق التخديم — تُعرَض مباشرةً بعد نجاح تسجيل المستودع (top-level، بلا نافبار)
      GoRoute(
        path: TRoutes.whServiceAreas,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const WhServiceAreasPage(),
      ),

      // الملف الشخصي للمستودع (بيانات + تعديل مناطق التغطية)
      GoRoute(
        path: TRoutes.whProfile,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const WhProfilePage(),
      ),

      // تفاصيل عرض البيع عند المستودع — شاشة مالك لا شاشة شراء

      // تفاصيل الطلب الوارد — شاشة قرار لا ورقة قراءة
      // لوح طلبات التسعير للمستودع — يُفتح من عدّاد الرئيسية لا من تبويب
      GoRoute(
        path: TRoutes.whTenders,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const WhTendersPage(),
      ),

      // إعدادات الطلبيات — الحدّ الأدنى الذي يضبطه كل مستودع لنفسه
      GoRoute(
        path: TRoutes.whOrderSettings,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const WhOrderSettingsPage(),
      ),

      // موظّفو المستودع — للمدير فقط (الخادم يفرضها، والمدخل مخفيّ عن الموظّف)
      GoRoute(
        path: TRoutes.whUsers,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const WhUsersPage(),
      ),

      // إعلانات الخصم — يُنشئها المستودع ويراها الصيدليون في ملفه
      GoRoute(
        path: TRoutes.whAnnouncements,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const WhAnnouncementsPage(),
      ),

      // ── المحادثات المباشرة ───────────────────────────────────────────────
      // phConversations صارت branch في الشيل (index 2) — لا مسار مستقل لها.
      GoRoute(
        path: TRoutes.phConversationDetailPattern,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) => ConversationChatPage(
          conversationId: state.pathParameters['conversationId']!,
          title: state.uri.queryParameters['title'] ?? 'محادثة',
          draft: state.uri.queryParameters['draft'],
          otherPartyId: state.uri.queryParameters['partyId'],
          otherPartyType: state.uri.queryParameters['partyType'],
          isWarehouse: false,
        ),
      ),
      // whConversations صارت branch في الشيل (index 2) — لا مسار مستقل لها.
      GoRoute(
        path: TRoutes.whConversationDetailPattern,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) => ConversationChatPage(
          conversationId: state.pathParameters['conversationId']!,
          title: state.uri.queryParameters['title'] ?? 'محادثة',
          draft: state.uri.queryParameters['draft'],
          otherPartyId: state.uri.queryParameters['partyId'],
          otherPartyType: state.uri.queryParameters['partyType'],
          isWarehouse: true,
        ),
      ),

      // البحث عن دواء (الصيدلي) — يُفتح من الرئيسية
      GoRoute(
        path: TRoutes.phMedicineSearch,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const PhMedicineSearchPage(),
      ),

      // استيراد قائمة الأدوية — Excel / PDF (قريباً)
      GoRoute(
        path: TRoutes.phImportMedicines,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const PhImportMedicinesPage(),
      ),

      // إعادة تعيين إجبارية لكلمة المرور — خارج أي Shell: لا تبويبات
      // سفلية ولا رجوع، فالحساب محجوب حتى يُغيّرها.
      GoRoute(
        path: TRoutes.forcePasswordChange,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const ForcePasswordChangePage(),
      ),

      // كاتالوج المستودعات — «من يبيعه الآن وبكم؟»، يُفتح من الرئيسية
      // ومن الكتالوج الوطني معاً.
      GoRoute(
        path: TRoutes.phWarehouseCatalogOfPattern,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) => PhWarehouseCatalogPage(
          initialWarehouseId: state.pathParameters['warehouseId'],
          initialWarehouseName: state.uri.queryParameters['name'],
        ),
      ),
      // المدخل يفتح المستودعات لا الأدوية: سؤال الصيدلي الأول «من
      // يخدمني؟»، وكتالوج كلٍّ منها خلف بطاقته.
      GoRoute(
        path: TRoutes.phWarehouseCatalog,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const PhWarehousesPage(),
      ),

      // بحث الأسعار المقارن — عروض وتسعير مباشر معاً، ومنه تُبنى السلّة.
      // `q` يأتي من بحث الرئيسية فيُعبَّأ ويُنفَّذ مباشرةً.
      GoRoute(
        path: TRoutes.phPriceSearch,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) => PhPriceSearchPage(
          initialQuery: state.uri.queryParameters['q'],
          warehouseId: state.uri.queryParameters['warehouseId'],
          warehouseName: state.uri.queryParameters['warehouseName'],
          catalogItemId: state.uri.queryParameters['catalogItemId'],
          includeAlternatives: state.uri.queryParameters['alternatives'] == '1',
        ),
      ),

      // السلّة — محفوظة على الخادم ومجمَّعة حسب المستودع، وكل مجموعة
      // تُتمّ طلبيةً مستقلّة.
      GoRoute(
        path: TRoutes.phCart,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const PhCartPage(),
      ),

      // الملف الشخصي للصيدلية
      GoRoute(
        path: TRoutes.phProfile,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const PhProfilePage(),
      ),

      // تقرير مشترياتي
      GoRoute(
        path: TRoutes.phReports,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const PhReportsPage(),
      ),

      // تقرير طلبات التسعير
      GoRoute(
        path: TRoutes.phTenderReports,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const PhTenderReportsPage(),
      ),

      // تفاصيل عرض بيع — شاشة كاملة لأن منها تُنشأ الطلبية (اختيار أصناف
      // وكميات)، لا ورقة سفلية للقراءة.
      GoRoute(
        path: TRoutes.phOfferDetailPattern,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) =>
            PhOfferDetailPage(offerId: state.pathParameters['offerId']!),
      ),

      // طلبات التسعير: الإنشاء قبل المقارنة — «create» نصٌّ ثابت ولو
      // جاء بعده نمط بمعرّف، فالترتيب هنا يمنع التقاط «create» كمعرّف.
      GoRoute(
        path: TRoutes.phCreateTender,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const PhCreateTenderPage(),
      ),
      GoRoute(
        path: TRoutes.phCompareQuotationsPattern,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) => PhCompareQuotationsPage(
          requestId: state.pathParameters['requestId']!,
        ),
      ),

      // تفاصيل طلبية التوريد — المسار والأصناف والفاتورة ومشاركة PDF
      GoRoute(
        path: TRoutes.phOrderDetailPattern,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) =>
            PhOrderDetailPage(orderId: state.pathParameters['orderId']!),
      ),

      // ملف مستودع بعينه — يُفتح من تبويب المستودعات في الشيل أو من عرض بيع.
      // القائمة (/warehouses) صارت branch في الشيل أدناه.
      GoRoute(
        path: TRoutes.phWarehouseProfilePattern,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) => PhWarehouseProfilePage(
          warehouseId: state.pathParameters['warehouseId']!,
        ),
      ),

      // طلبات التسعير — قائمة (top-level, بلا شريط تنقل)
      // تُفتح من «طلب تسعير جديد» أو من التقارير أو عبر الإشعارات.
      GoRoute(
        path: TRoutes.phTenders,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const PhTendersPage(),
      ),

      // قائمة المستودعات — أُزيلت من شريط التنقل لكنّها تظل متاحة
      // من الرئيسية وملفات العروض والمحادثات.
      GoRoute(
        path: TRoutes.phWarehouses,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const PhWarehousesPage(),
      ),

      // Pharmacy shell
      StatefulShellRoute.indexedStack(
        builder: (context, _, shell) => PhShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: TRoutes.phHome,
                builder: (_, _) => const PhHomePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: TRoutes.phOrders,
                builder: (_, _) => const PhOrdersPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: TRoutes.phConversations,
                builder: (_, _) => const ConversationsPage(isWarehouse: false),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: TRoutes.phOffers,
                builder: (_, _) => const PhOffersPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: TRoutes.phMore,
                builder: (_, _) => const PhMorePage(),
              ),
            ],
          ),
        ],
      ),

      // Warehouse shell — الرئيسية، الطلبات، الرسائل، أدويتي، حسابي.
      StatefulShellRoute.indexedStack(
        builder: (context, _, shell) => WhShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: TRoutes.whHome,
                builder: (_, _) => const WhHomePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: TRoutes.whOrders,
                builder: (_, _) => const WhOrdersPage(),
                routes: [
                  // داخل الفرع لا فوق الجذر: الدفعُ إلى التفاصيل يُبقي
                  // الشريطَ الجانبي وشريطَ الحالة قائمَين. وكان مساراً
                  // جذرياً يحلّ محلّ الهيكل كلّه، فتختفي أقسامُ
                  // البرنامج كلّما فُتح طلب.
                  GoRoute(
                    path: ':orderId',
                    builder: (_, state) => WhOrderDetailPage(
                      orderId: state.pathParameters['orderId']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: TRoutes.whConversations,
                builder: (_, _) => const ConversationsPage(isWarehouse: true),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: TRoutes.whMedicines,
                builder: (_, _) => const WhMedicinesPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: TRoutes.whMore,
                builder: (_, _) => const WhMorePage(),
              ),
            ],
          ),
          // ── العروض: فرعٌ سادس ─────────────────────────────────────
          // كانت مساراً جذرياً يحلّ محلّ الهيكل كلّه، فيختفي الشريطُ
          // الجانبي وشريطُ الحالة كلّما فُتحت العروض — بخلاف الطلبات.
          // وأُضيفت آخراً فلا يتغيّر رقمُ فرعٍ قائم؛ وموضعُها في شريط
          // التنقّل يُحدَّد بـ`branch` لا بترتيب الفروع.
          //
          // و«إنشاء عرض» يبقى مساراً جذرياً مقصوداً: معالجٌ يُملأ على
          // ثلاث مراحل، وإخفاءُ التنقّل فيه يحمي ما كُتب من ضغطةٍ عابرة.
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: TRoutes.whOffers,
                builder: (_, _) => const WhOffersPage(),
                routes: [
                  GoRoute(
                    path: ':offerId',
                    builder: (_, state) => WhOfferDetailPage(
                      offerId: state.pathParameters['offerId']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

class _PlaceholderPage extends StatelessWidget {
  const _PlaceholderPage({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: Center(child: Text('$title — قريباً')),
  );
}
