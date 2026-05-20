import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:easy_localization/easy_localization.dart';
import 'restart_widget.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'home.dart';
import 'sales.dart';

import 'sorting_service.dart';
import 'notification_service.dart'; 

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await EasyLocalization.ensureInitialized();

  await Supabase.initialize(
    url: 'https://mawxgfsrbkpqzuzxbrku.supabase.co',
    anonKey: 'sb_publishable_s3g2Fmt1RppcOc8ePmueMw_360O1yo0',
    realtimeClientOptions: const RealtimeClientOptions(
      eventsPerSecond: 10,
    ),
  );

  await SortingService.instance.init();

  await NotificationService.instance.init();
  await NotificationService.instance.requestPermissions();

  final prefs = await SharedPreferences.getInstance();

  print("🔍 PREFS selectedLocale: ${prefs.getString('selectedLocale')}");
  print("🔍 PREFS selectedCountry: ${prefs.getString('selectedCountry')}");

  final initialMarketPrice = prefs.getString('market_price') ?? "0";
  final notificationsEnabled = prefs.getBool('notifications_enabled') ?? false;

  await SalesStorage().loadSales();

  final savedLangCode = prefs.getString('selectedLocale') ?? 'en';
  final savedCountryCode = prefs.getString('selectedCountry') ?? '';

  Locale startLocale;
  if (savedCountryCode.isNotEmpty) {
    startLocale = Locale(savedLangCode, savedCountryCode);
  } else {
    startLocale = Locale(savedLangCode);
  }

  print('🧩 Loading with locale: $startLocale');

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

    return MaterialApp(
      title: 'QSAC',
      debugShowCheckedModeBanner: false,

      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),

      localizationsDelegates: context.localizationDelegates,
      supportedLocales: context.supportedLocales,
      locale: context.locale,

      localeResolutionCallback: (locale, supportedLocales) {
        return context.locale;
      },

      home: HomePage(
        title: 'QSAC',
        initialMarketPrice: initialMarketPrice,
      ),
    );
  }
}
