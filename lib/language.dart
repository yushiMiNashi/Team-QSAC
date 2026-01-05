import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:easy_localization/easy_localization.dart';

class LanguagePage extends StatefulWidget {
  const LanguagePage({super.key});

  @override
  State<LanguagePage> createState() => _LanguageSelectorState();
}

class _LanguageSelectorState extends State<LanguagePage> {
  // ---------------------------------------------------------
  // 1. STATE VARIABLES & CONFIGURATION
  // ---------------------------------------------------------

  String selectedLang = "English";
  final List<String> languages = ["English", "Bisaya", "Tagalog"];
  bool _showSuccess = false; // Used for animation visibility

  // Mapping Display Names to Locale Codes
  // Note: 'ja' is currently used as the placeholder code for 'Bisaya' (Cebuano)
  final Map<String, Locale> _localeMap = {
    'English': const Locale('en'),
    'Bisaya': const Locale('ja'),
    'Tagalog': const Locale('tl'),
  };

  // ---------------------------------------------------------
  // 2. LIFECYCLE METHODS
  // ---------------------------------------------------------

  @override
  void initState() {
    super.initState();
    _loadLanguage();
  }

  // ---------------------------------------------------------
  // 3. LOGIC: LOAD & SAVE
  // ---------------------------------------------------------

  /// Loads the saved language from SharedPreferences and updates the UI selection
  Future<void> _loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final savedLocaleCode = prefs.getString('selectedLocale') ?? 'en';
    final savedCountryCode = prefs.getString('selectedCountry') ?? '';

    // Find the display name (key) based on the saved locale code (value)
    final name = _localeMap.entries
        .firstWhere(
          (e) =>
              e.value.languageCode == savedLocaleCode &&
              (e.value.countryCode ?? '') == savedCountryCode,
          orElse: () => const MapEntry('English', Locale('en')),
        )
        .key;

    setState(() {
      selectedLang = name;
    });
  }

  /// Saves preference, shows loading dialog, applies changes, and shows feedback
  Future<void> _saveLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final locale = _localeMap[selectedLang] ?? const Locale('en');

    // Step A: Save chosen locale to local storage
    await prefs.setString('selectedLocale', locale.languageCode);
    await prefs.setString('selectedCountry', locale.countryCode ?? '');

    // Step B: Show Loading Dialog
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => _LanguageLoadingDialog(locale),
    );

    // Step C: Artificial delay for UX (Pre-change)
    await Future.delayed(const Duration(milliseconds: 1000));

    // Step D: Apply locale using EasyLocalization
    await context.setLocale(locale);
    print('✅ Locale applied: ${context.locale}');

    // Step E: Artificial delay for UX (Post-change)
    await Future.delayed(const Duration(milliseconds: 4000));

    // Step F: Close Dialog
    if (mounted) Navigator.of(context, rootNavigator: true).pop();

    // Step G: Show Success SnackBar
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('language_updated'.tr()),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ---------------------------------------------------------
  // 4. UI BUILD
  // ---------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    print("🈶 Current locale in AppBar: ${context.locale}");

    return Scaffold(
      backgroundColor: const Color(0xFFe9e7e8),

      // --- AppBar Section ---
      appBar: AppBar(
        backgroundColor: const Color(0xFF3f2e26),
        automaticallyImplyLeading: false,
        flexibleSpace: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Stack(
                alignment: Alignment.centerLeft,
                children: [
                  // Back Button
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: const Padding(
                      padding: EdgeInsets.only(left: 20, bottom: 3),
                      child: Icon(Icons.arrow_back_ios,
                          color: Colors.white, size: 22),
                    ),
                  ),
                  // Title
                  Center(
                    child: Text(
                      tr('language_title'),
                      // Key forces rebuild when locale changes
                      key: ValueKey(context.locale.toString()),
                      style: const TextStyle(color: Colors.white, fontSize: 18),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),

      // --- Body Section ---
      body: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Language Selection List
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: languages.map((lang) {
                  final isSelected = lang == selectedLang;
                  return Column(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () {
                          setState(() {
                            selectedLang = lang;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          width: double.infinity,
                          height: 60,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                lang,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w400,
                                  color: Color(0xFF565656),
                                ),
                              ),
                              if (isSelected)
                                const Icon(Icons.check,
                                    color: Colors.green, size: 22),
                            ],
                          ),
                        ),
                      ),
                      // Divider logic: Show for all except the last item
                      if (lang != languages.last)
                        const Divider(
                          color: Colors.grey,
                          thickness: 1,
                          height: 0,
                        ),
                    ],
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 10),

            // Description Text
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'select_language_desc'.tr(),
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.grey,
                  height: 1.2,
                ),
              ),
            ),

            const SizedBox(height: 10),

            // Update Button
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _saveLanguage,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFC9B7AB),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  'update'.tr(),
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w500),
                ),
              ),
            ),

            const SizedBox(height: 10),

            // Success Animation (Sliding Text)
            AnimatedSlide(
              duration: const Duration(milliseconds: 400),
              offset: _showSuccess ? Offset.zero : const Offset(0, -0.5),
              curve: Curves.easeInOut,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 400),
                opacity: _showSuccess ? 1 : 0,
                child: Padding(
                  padding: const EdgeInsets.only(top: 5, right: 5),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      'language_updated'.tr(),
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 15,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------
// 5. HELPER WIDGETS
// ---------------------------------------------------------

class _LanguageLoadingDialog extends StatelessWidget {
  final Locale locale;
  const _LanguageLoadingDialog(this.locale);

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      backgroundColor: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 30,
              height: 30,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
            const SizedBox(width: 20),
            Expanded( 
              child: Text(
                'updating_language'.tr(),
                style: const TextStyle(fontSize: 16, color: Colors.black87),
                maxLines: 2, // Allow up to two lines
                overflow: TextOverflow.ellipsis, // Truncate if it's still too long
              ),
           ),
          ],
        ),
      ),
    );
  }
}
