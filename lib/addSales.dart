import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:shared_preferences/shared_preferences.dart'; // Import added

class AddSalesDialog extends StatefulWidget {
  final Map<String, String>? existingSale;
  const AddSalesDialog({super.key, this.existingSale});

  @override
  State<AddSalesDialog> createState() => _AddSalesDialogState();
}

class _AddSalesDialogState extends State<AddSalesDialog> {
  // State Variables
  int selectedMonth = DateTime.now().month;
  int selectedDate = DateTime.now().day;

  final TextEditingController priceController = TextEditingController();
  final TextEditingController kiloController = TextEditingController();

  // Validation State
  bool isKiloError = false;
  bool isPriceError = false;
  String? kiloErrorText;
  String? priceErrorText;

  // Market Price Variable
  double? _marketPrice;

  @override
  void initState() {
    super.initState();

    // 1. Load the market price from SharedPreferences
    _loadMarketPrice();

    // 2. Add listener to Kilo Controller to trigger auto-calculation
    kiloController.addListener(_onKiloChanged);

    // Pre-fill data if editing an existing sale
    if (widget.existingSale != null) {
      final date = DateTime.parse(widget.existingSale!['date']!);
      selectedMonth = date.month;
      selectedDate = date.day;
      kiloController.text = widget.existingSale!['kilo']!;
      priceController.text = widget.existingSale!['price']!;
    } else {
      kiloController.text = "";
      priceController.text = "";
    }
  }

  @override
  void dispose() {
    // Remove listener to prevent memory leaks
    kiloController.removeListener(_onKiloChanged);
    kiloController.dispose();
    priceController.dispose();
    super.dispose();
  }

  // --- Logic to Load Market Price ---
  Future<void> _loadMarketPrice() async {
    final prefs = await SharedPreferences.getInstance();
    final priceString = prefs.getString('market_price');
    if (priceString != null && priceString.isNotEmpty) {
      setState(() {
        _marketPrice = double.tryParse(priceString);
      });
    }
  }

  // --- Logic to Auto-Calculate Price ---
  void _onKiloChanged() {
    // If we don't have a market price, or input is empty, do nothing
    if (_marketPrice == null || kiloController.text.isEmpty) return;

    // Parse the current kilo input
    final kiloInput = double.tryParse(kiloController.text);

    if (kiloInput != null) {
      // Calculate Total
      final calculatedPrice = kiloInput * _marketPrice!;

      // Update Price Controller
      // NOTE: Your price input has 'FilteringTextInputFormatter.digitsOnly',
      // so we must round to the nearest integer.
      // If you want decimals, remove that formatter in the build method.
      priceController.text = calculatedPrice.round().toString();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // -------------------------------------------------------
          // 1. HEADER (Remains Fixed)
          // -------------------------------------------------------
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
            decoration: const BoxDecoration(
              color: Color(0xFF573826),
              borderRadius: BorderRadius.vertical(top: Radius.circular(15)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "add_sales".tr(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: const Icon(Icons.close, color: Colors.white),
                ),
              ],
            ),
          ),

          // -------------------------------------------------------
          // 2. SCROLLABLE BODY
          // -------------------------------------------------------
          Flexible(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // --- Month & Date Row ---
                    Row(
                      children: [
                        // Month Dropdown
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text("month".tr()),
                              const SizedBox(height: 5),
                              Container(
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.grey),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 8),
                                child: DropdownButtonFormField<int>(
                                  value: selectedMonth,
                                  decoration: const InputDecoration(
                                    border: InputBorder.none,
                                  ),
                                  items: List.generate(
                                    12,
                                    (index) => DropdownMenuItem(
                                      value: index + 1,
                                      child: Text(
                                        (index + 1).toString().padLeft(2, '0'),
                                      ),
                                    ),
                                  ),
                                  onChanged: (value) {
                                    setState(() {
                                      selectedMonth = value!;
                                    });
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(width: 10),

                        // Date Dropdown
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text("date".tr()),
                              const SizedBox(height: 5),
                              Container(
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.grey),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 8),
                                child: DropdownButtonFormField<int>(
                                  value: selectedDate,
                                  decoration: const InputDecoration(
                                    border: InputBorder.none,
                                  ),
                                  items: List.generate(
                                    31,
                                    (index) => DropdownMenuItem(
                                      value: index + 1,
                                      child: Text(
                                        (index + 1).toString().padLeft(2, '0'),
                                      ),
                                    ),
                                  ),
                                  onChanged: (value) {
                                    setState(() {
                                      selectedDate = value!;
                                    });
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 15),

                    // --- Kilo Input ---
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RichText(
                          text: TextSpan(
                            text: "sale_kilo".tr(),
                            style: const TextStyle(
                                color: Colors.black, fontSize: 14),
                            children: const [
                              TextSpan(
                                text: "*",
                                style: TextStyle(color: Colors.red),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: isKiloError ? Colors.red : Colors.grey,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: kiloController,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    // Use allow decimal if you want e.g. 1.5 kg
                                    // Currently keeping digitsOnly as per your original code
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(5),
                                  ],
                                  decoration: const InputDecoration(
                                    hintText: "0",
                                    hintStyle: TextStyle(color: Colors.grey),
                                    border: InputBorder.none,
                                  ),
                                ),
                              ),
                              const Text(
                                "kg",
                                style: TextStyle(fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ),
                        if (isKiloError)
                          Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Text(
                              kiloErrorText ?? "",
                              style: const TextStyle(
                                  color: Colors.red, fontSize: 12),
                            ),
                          ),
                      ],
                    ),

                    const SizedBox(height: 15),

                    // --- Price Input ---
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RichText(
                          text: TextSpan(
                            text: "sale_price".tr(),
                            style: const TextStyle(
                                color: Colors.black, fontSize: 14),
                            children: const [
                              TextSpan(
                                text: "*",
                                style: TextStyle(color: Colors.red),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: isPriceError ? Colors.red : Colors.grey,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: priceController,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(10)
                                  ],
                                  decoration: const InputDecoration(
                                    hintText: "0",
                                    hintStyle: TextStyle(color: Colors.grey),
                                    border: InputBorder.none,
                                  ),
                                ),
                              ),
                              const Text(
                                "PHP",
                                style: TextStyle(fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ),
                        if (isPriceError)
                          Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Text(
                              priceErrorText ?? "",
                              style: const TextStyle(
                                  color: Colors.red, fontSize: 12),
                            ),
                          ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // -------------------------------------------------------
                    // 3. SAVE BUTTON
                    // -------------------------------------------------------
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _validateAndSave,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFDAAB80),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                        child: Text("save".tr()),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _validateAndSave() {
    setState(() {
      // Validate Kilo
      if (kiloController.text.isEmpty) {
        isKiloError = true;
        kiloErrorText = "error_invalid_kilo".tr();
      } else if (double.tryParse(kiloController.text) == null) {
        isKiloError = true;
        kiloErrorText = "error_invalid_number".tr();
      } else {
        isKiloError = false;
        kiloErrorText = null;
      }

      // Validate Price
      if (priceController.text.isEmpty) {
        isPriceError = true;
        priceErrorText = "error_invalid_price".tr();
      } else if (double.tryParse(priceController.text) == null) {
        isPriceError = true;
        priceErrorText = "error_invalid_number".tr();
      } else {
        isPriceError = false;
        priceErrorText = null;
      }
    });

    // If either has error, stop
    if (isKiloError || isPriceError) return;

    final now = DateTime.now();
    final formattedMonth = selectedMonth.toString().padLeft(2, '0');
    final formattedDate = selectedDate.toString().padLeft(2, '0');

    final saleData = {
      "date": "${now.year}-$formattedMonth-$formattedDate", // yyyy-MM-dd
      "time":
          "${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}",
      "kilo": kiloController.text,
      "price": priceController.text,
    };

    Navigator.of(context).pop(saleData);
  }
}
