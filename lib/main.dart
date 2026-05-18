import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:easy_localization/easy_localization.dart';
import 'restart_widget.dart';
import 'package:supabase_flutter/supabase_flutter.dart'; //supabase

// --- App Screens ---
import 'home.dart';
import 'sales.dart';

// --- Services ---
import 'sorting_service.dart';
import 'notification_service.dart'; 

Future<void> main() async {
  // ---------------------------------------------------------
  // 1. FRAMEWORK INITIALIZATION
  // ---------------------------------------------------------
  WidgetsFlutterBinding.ensureInitialized();
  await EasyLocalization.ensureInitialized();

  // ---------------------------------------------------------
  // 2. SUPABASE INITIALIZATION (ADD THIS)
  // ---------------------------------------------------------
  await Supabase.initialize(
    url: 'https://mawxgfsrbkpqzuzxbrku.supabase.co',
    anonKey: 'sb_publishable_s3g2Fmt1RppcOc8ePmueMw_360O1yo0',
    // Optional: Enable realtime by default
    realtimeClientOptions: const RealtimeClientOptions(
      eventsPerSecond: 10,
    ),
  );

  // ---------------------------------------------------------
  // 2. SERVICE INITIALIZATION
  // ---------------------------------------------------------
  // Initialize the sorting mechanism logic
  await SortingService.instance.init();

  // Initialize notifications and request permission immediately
  await NotificationService.instance.init();
  await NotificationService.instance.requestPermissions();

  // ---------------------------------------------------------
  // 3. DATA LOADING (SHARED PREFERENCES)
  // ---------------------------------------------------------
  final prefs = await SharedPreferences.getInstance();

  // Debug: Check stored locale settings
  print("🔍 PREFS selectedLocale: ${prefs.getString('selectedLocale')}");
  print("🔍 PREFS selectedCountry: ${prefs.getString('selectedCountry')}");

  // Preload app configuration data
  final initialMarketPrice = prefs.getString('market_price') ?? "0";
  final notificationsEnabled = prefs.getBool('notifications_enabled') ?? false;

  // Load Sales Data into memory
  await SalesStorage().loadSales();

  // ---------------------------------------------------------
  // 4. LANGUAGE & LOCALIZATION SETUP
  // ---------------------------------------------------------
  // Retrieve saved language code (default to 'en' if not found)
  final savedLangCode = prefs.getString('selectedLocale') ?? 'en';
  final savedCountryCode = prefs.getString('selectedCountry') ?? '';

  // Construct the starting Locale object based on saved preferences
  Locale startLocale;
  if (savedCountryCode.isNotEmpty) {
    startLocale = Locale(savedLangCode, savedCountryCode);
  } else {
    startLocale = Locale(savedLangCode);
  }

  print('🧩 Loading with locale: $startLocale');

  // ---------------------------------------------------------
  // 5. RUN APP
  // ---------------------------------------------------------
  runApp(
    RestartWidget(
      child: EasyLocalization(
        supportedLocales: const [
          Locale('en'),
          Locale('tl'),
          Locale('ja'),
        ],
        path: 'assets/translations',
        startLocale: startLocale,
        fallbackLocale: const Locale('en'),
        useFallbackTranslations: true,
        useOnlyLangCode: false,
        assetLoader: const RootBundleAssetLoader(),
        child: MyApp(
          initialMarketPrice: initialMarketPrice,
          notificationsEnabled: notificationsEnabled,
          savedLangCode: savedLangCode,
          savedCountryCode: savedCountryCode,
          startLocale: startLocale,
        ),
      ),
    ),
  );
}

class MyApp extends StatelessWidget {
  final String initialMarketPrice;
  final bool notificationsEnabled;
  final String savedLangCode;
  final String savedCountryCode;
  final Locale startLocale;

  const MyApp({
    super.key,
    required this.initialMarketPrice,
    required this.notificationsEnabled,
    required this.savedLangCode,
    required this.savedCountryCode,
    required this.startLocale,
  });

  @override
  Widget build(BuildContext context) {
    // Debug Logging for Localization Context
    print("🌍 Loaded locale: ${context.locale}");
    print('💾 Saved language: $savedLangCode / $savedCountryCode');
    print('🌍 Start locale: $startLocale');
    print('🗂 Translation path: assets/translations');
    print('🌐 Supported locales: ${context.supportedLocales}');

    return MaterialApp(
      title: 'QSAC',
      debugShowCheckedModeBanner: false,

      // --- Theme Configuration ---
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),

      // --- Localization Configuration ---
      localizationsDelegates: context.localizationDelegates,
      supportedLocales: context.supportedLocales,
      locale: context.locale,

      // Callback to ensure EasyLocalization settings take precedence
      // over system settings or default Material/Cupertino behavior.
      localeResolutionCallback: (locale, supportedLocales) {
        return context.locale;
      },

      // --- Home Screen ---
      home: HomePage(
        title: 'QSAC',
        initialMarketPrice: initialMarketPrice,
      ),
    );
  }
}
