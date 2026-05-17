import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:easy_localization/easy_localization.dart';
import 'sorting_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MarketPricePage extends StatefulWidget {
  final ValueChanged<String> onPriceChanged;
  final String initialPrice;

  const MarketPricePage({
    super.key,
    required this.onPriceChanged,
    this.initialPrice = "0",
  });

  @override
  State<MarketPricePage> createState() => _MarketPricePageState();
}

class _MarketPricePageState extends State<MarketPricePage> {
  // ---------------------------------------------------------
  // 1. STATE VARIABLES (Split into Good & Bad)
  // ---------------------------------------------------------
  final TextEditingController _goodController = TextEditingController();
  final TextEditingController _badController = TextEditingController();
  String? _errorText;
  bool _showSuccess = false;
  bool _isSaving = false;

  // ---------------------------------------------------------
  // 2. LIFECYCLE METHODS
  // ---------------------------------------------------------
  @override
  void initState() {
    super.initState();
    _goodController.text = widget.initialPrice;
    _badController.text = "0";
    _loadSavedPrices(); // Auto-load existing saved prices from storage
  }

  @override
  void dispose() {
    _goodController.dispose();
    _badController.dispose();
    super.dispose();
  }

  // Helper method to look up locally saved entries on load
  Future<void> _loadSavedPrices() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      String? savedGood = prefs.getString('market_price_good');
      String? savedBad = prefs.getString('market_price_bad');
      if (savedGood != null) _goodController.text = savedGood;
      if (savedBad != null) _badController.text = savedBad;
    });
  }

  // ---------------------------------------------------------
  // 3. LOGIC
  // ---------------------------------------------------------
  Future<void> _handleSave() async {
    String goodValue = _goodController.text.trim();
    String badValue = _badController.text.trim();

    // 1. Validation
    if (goodValue.isEmpty || badValue.isEmpty) {
      setState(() => _errorText = "Please enter prices for both categories.");
      return;
    }

    double? goodPrice = double.tryParse(goodValue);
    double? badPrice = double.tryParse(badValue);
    if (goodPrice == null || badPrice == null) {
      setState(() => _errorText = "error_invalid_number".tr());
      return;
    }

    // 2. Start UI Loading State
    setState(() {
      _errorText = null;
      _isSaving = true;
    });

    try {
      // 3. STEP A: SAVE LOCALLY (SharedPreferences)
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('market_price_good', goodValue);
      await prefs.setString('market_price_bad', badValue);

      // 4. STEP B: SAVE TO CLOUD (Supabase via SortingService)
      // Calls our new custom dual-pricing method
      await SortingService.instance.updateMarketPrices(goodPrice, badPrice);

      // 5. Success Notifications
      widget.onPriceChanged(
          goodValue); // Safe fallback callback for parent text state
      _showSuccessMessage();
      FocusScope.of(context).unfocus();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Prices synced to cloud!")),
      );
    } catch (e) {
      // Offline / Error Fallback
      widget.onPriceChanged(goodValue);
      _showSuccessMessage();
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _showSuccessMessage() {
    setState(() => _showSuccess = true);
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) setState(() => _showSuccess = false);
    });
  }

  // ---------------------------------------------------------
  // 4. UI BUILD
  // ---------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFe9e7e8),
      appBar: AppBar(
        backgroundColor: const Color(0xFF3f2e26),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'market_price_title'.tr(),
          style: const TextStyle(color: Colors.white, fontSize: 18),
        ),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 10),

            // --- GOOD QUALITY PRICE INPUT ---
            Text(
              "High Grade Beans Price",
              style: const TextStyle(
                  fontSize: 15,
                  color: Colors.black54,
                  fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 5),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              height: 60,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: const Color(0xFFD9A57E),
                  width: 1.5,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: TextField(
                        controller: _goodController,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                              RegExp(r'^\d*\.?\d*')),
                        ],
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          hintText: "0",
                          hintStyle: TextStyle(color: Colors.grey),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text("PHP/kg",
                      style: TextStyle(fontSize: 16, color: Colors.black54)),
                ],
              ),
            ),

            const SizedBox(height: 15),

            // --- BAD QUALITY PRICE INPUT ---
            Text(
              "Low Grade Beans Price",
              style: const TextStyle(
                  fontSize: 15,
                  color: Colors.black54,
                  fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 5),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              height: 60,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: const Color(0xFF3f2e26),
                  width: 1.5,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: TextField(
                        controller: _badController,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                              RegExp(r'^\d*\.?\d*')),
                        ],
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          hintText: "0",
                          hintStyle: TextStyle(color: Colors.grey),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text("PHP/kg",
                      style: TextStyle(fontSize: 16, color: Colors.black54)),
                ],
              ),
            ),

            // Error Message Display
            if (_errorText != null)
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 5),
                child: Text(
                  _errorText!,
                  style: const TextStyle(color: Colors.red, fontSize: 12),
                ),
              ),

            const SizedBox(height: 20),

            // Save Button
            GestureDetector(
              onTap: _isSaving ? null : _handleSave,
              child: Container(
                width: double.infinity,
                alignment: Alignment.center,
                height: 45,
                decoration: BoxDecoration(
                  color: _isSaving ? Colors.grey : const Color(0xFFC9B7AB),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: _isSaving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : Text(
                        "save".tr(),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w500),
                      ),
              ),
            ),

            // Success Notification Slide Animation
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
                      "price_updated".tr(),
                      style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 15,
                          fontWeight: FontWeight.w400),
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
