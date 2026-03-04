import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:easy_localization/easy_localization.dart';
import 'sorting_service.dart'; // <--- Add this line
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
  // 1. STATE VARIABLES
  // ---------------------------------------------------------
  final TextEditingController _controller = TextEditingController();
  String? _errorText;
  bool _showSuccess = false;
  bool _isSaving = false; // NEW: Track database status

  // ---------------------------------------------------------
  // 2. LIFECYCLE METHODS
  // ---------------------------------------------------------
  @override
  void initState() {
    super.initState();
    _controller.text = widget.initialPrice;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------
  // 3. LOGIC
  // ---------------------------------------------------------

  // ---------------------------------------------------------
  // 3. LOGIC (Merged & Improved)
  // ---------------------------------------------------------

  Future<void> _handleSave() async {
    String value = _controller.text.trim();

    // 1. Validation
    if (value.isEmpty) {
      setState(() => _errorText = "please_enter_price".tr());
      return;
    }

    double? price = double.tryParse(value);
    if (price == null) {
      setState(() => _errorText = "error_invalid_number".tr());
      return;
    }

    // 2. Start UI Loading State
    setState(() {
      _errorText = null;
      _isSaving = true;
    });

    try {
      // 3. STEP A: SAVE LOCALLY (Immediate - works even if offline)
      // This is our safety net so the AddSalesDialog always has a value.
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('market_price', value);

      // 4. STEP B: SAVE TO CLOUD (Supabase)
      // We try to update the master record and the history simultaneously.
      final supabase = Supabase.instance.client;

      await Future.wait([
        // Update the master settings row (ID: 1)
        supabase
            .from('admin_settings')
            .update({'market_price': price}).eq('id', 1),
        // Update the history/logging via your service
        SortingService.instance.updateMarketPrice(price),
      ]);

      // 5. Success Notifications
      widget.onPriceChanged(value);
      _showSuccessMessage();
      FocusScope.of(context).unfocus();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Price synced to cloud!")),
      );
    } catch (e) {
      // 6. Offline / Error Fallback
      // If the cloud fails, the local price is ALREADY saved in Step 3.
      // ScaffoldMessenger.of(context).showSnackBar(
      //   SnackBar(
      //     content:
      //         Text("saved_locally_offline".tr()), // "Saved locally (Offline)"
      //     backgroundColor: Colors.orange,
      //   ),
      // );

      // We still update the UI parent because the local value changed
      widget.onPriceChanged(value);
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

      // --- AppBar ---
      // --- AppBar ---
      appBar: AppBar(
        backgroundColor: const Color(0xFF3f2e26),
        elevation: 0,
        // Using leading for the back button is cleaner than a Stack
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

      // --- Body ---
      body: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 10),

            // Label
            Text(
              "change_market_price".tr(),
              style: const TextStyle(
                  fontSize: 16,
                  color: Colors.black54,
                  fontWeight: FontWeight.w400),
            ),

            const SizedBox(height: 5),

            // Input Field Container
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              height: 60,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: TextField(
                        controller: _controller,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d{0,1}\.?\d{0,5}'),
                          ),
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
                  // Keeping hardcoded PHP/kg as requested before,
                  // or change to translation if needed.
                  const Text(
                    "PHP/kg",
                    style: TextStyle(fontSize: 16, color: Colors.black54),
                  ),
                ],
              ),
            ),

            // Error Message
            if (_errorText != null)
              Padding(
                padding: const EdgeInsets.only(top: 5, left: 5),
                child: Text(
                  _errorText!,
                  style: const TextStyle(color: Colors.red, fontSize: 12),
                ),
              ),

            const SizedBox(height: 10),

            // Save Button
            // Save Button
            GestureDetector(
              onTap: _isSaving ? null : _handleSave, // Disable tap while saving
              child: Container(
                width: double.infinity,
                alignment: Alignment.center,
                height: 45,
                decoration: BoxDecoration(
                  // Use _isSaving here to change the color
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

            // Success Animation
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
