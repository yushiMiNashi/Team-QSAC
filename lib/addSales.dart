import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AddSalesDialog extends StatefulWidget {
  final Map<String, String>? existingSale;
  const AddSalesDialog({super.key, this.existingSale});

  @override
  State<AddSalesDialog> createState() => _AddSalesDialogState();
}

class _AddSalesDialogState extends State<AddSalesDialog> {
  int selectedMonth = DateTime.now().month;
  int selectedDate = DateTime.now().day;
  int yearToUse = DateTime.now().year;

  final TextEditingController priceController = TextEditingController();
  final TextEditingController kiloController = TextEditingController();

  double _currentMarketPrice = 0.0;
  bool isKiloError = false;
  bool isPriceError = false;
  String? kiloErrorText;
  String? priceErrorText;

  @override
  void initState() {
    super.initState();
    _loadMarketPrice();
    kiloController.addListener(_calculatePrice);

    if (widget.existingSale != null) {
      try {
        final rawDate = widget.existingSale!['date'] ?? "";
        if (rawDate.isNotEmpty) {
          final cleanDate = rawDate.split(' ')[0].split('T')[0];
          final date = DateTime.parse(cleanDate);
          selectedMonth = date.month;
          selectedDate = date.day;
          yearToUse = date.year;
        }
      } catch (e) {
        debugPrint("Date parse failed: $e");
      }
      kiloController.text = widget.existingSale!['kilo'] ?? "";
      priceController.text = widget.existingSale!['price'] ?? "";
    }
  }

  Future<void> _loadMarketPrice() async {
    final prefs = await SharedPreferences.getInstance();
    final savedPrice = prefs.getString('market_price') ?? "0";
    setState(() {
      _currentMarketPrice = double.tryParse(savedPrice) ?? 0.0;
    });
  }

  void _calculatePrice() {
    if (kiloController.text.isEmpty) {
      priceController.text = "";
      return;
    }
    final kilos = double.tryParse(kiloController.text) ?? 0.0;
    final total = kilos * _currentMarketPrice;

    // Only auto-fill if it's a new entry
    if (widget.existingSale == null) {
      priceController.text = total.toStringAsFixed(0);
    }
  }

  @override
  void dispose() {
    kiloController.removeListener(_calculatePrice);
    kiloController.dispose();
    priceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: SingleChildScrollView(
        // Prevents bottom overflow
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
              decoration: const BoxDecoration(
                color: Color(0xFF573826),
                borderRadius: BorderRadius.vertical(top: Radius.circular(15)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("add_sales".tr(),
                      style:
                          const TextStyle(color: Colors.white, fontSize: 16)),
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: const Icon(Icons.close, color: Colors.white),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Month & Date Row using the helper function
                  Row(
                    children: [
                      _buildDropdown("month".tr(), selectedMonth, 12, (v) {
                        setState(() => selectedMonth = v!);
                      }),
                      const SizedBox(width: 10),
                      _buildDropdown("date".tr(), selectedDate, 31, (v) {
                        setState(() => selectedDate = v!);
                      }),
                    ],
                  ),

                  const SizedBox(height: 15),

                  // Kilo Input
                  _buildInputField(
                    label: "sale_kilo".tr(),
                    controller: kiloController,
                    suffix: "kg",
                    isError: isKiloError,
                    errorText: kiloErrorText,
                  ),
                  const SizedBox(height: 15),

                  // Price Input
                  _buildInputField(
                    label: "sale_price".tr(),
                    controller: priceController,
                    suffix: "PHP",
                    isError: isPriceError,
                    errorText: priceErrorText,
                  ),

                  const SizedBox(height: 20),

                  // Save Button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _validateAndSave,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFDAAB80),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Text("save".tr()),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Helper for Dropdowns
  Widget _buildDropdown(
      String label, int value, int count, ValueChanged<int?> onChanged) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label),
          const SizedBox(height: 5),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
                border: Border.all(color: Colors.grey),
                borderRadius: BorderRadius.circular(5)),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: value,
                isExpanded: true,
                items: List.generate(
                    count,
                    (i) => DropdownMenuItem(
                        value: i + 1,
                        child: Text((i + 1).toString().padLeft(2, '0')))),
                onChanged: onChanged,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Helper for Input Fields
  Widget _buildInputField({
    required String label,
    required TextEditingController controller,
    required String suffix,
    required bool isError,
    String? errorText,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        const SizedBox(height: 5),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            border: Border.all(color: isError ? Colors.red : Colors.grey),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                      border: InputBorder.none, hintText: "0"),
                ),
              ),
              Text(suffix, style: const TextStyle(fontWeight: FontWeight.w500)),
            ],
          ),
        ),
        if (isError)
          Text(errorText ?? "",
              style: const TextStyle(color: Colors.red, fontSize: 12)),
      ],
    );
  }

  void _validateAndSave() {
    setState(() {
      isKiloError = kiloController.text.isEmpty;
      isPriceError = priceController.text.isEmpty;
    });

    if (isKiloError || isPriceError) return;

    final formattedMonth = selectedMonth.toString().padLeft(2, '0');
    final formattedDate = selectedDate.toString().padLeft(2, '0');
    final now = DateTime.now();

    final saleData = {
      "date": "$yearToUse-$formattedMonth-$formattedDate",
      "time": widget.existingSale?['time'] ??
          "${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}",
      "kilo": kiloController.text,
      "price": priceController.text,
      "id": widget.existingSale?['id'] ?? now.millisecondsSinceEpoch.toString(),
    };

    if (mounted) {
      FocusScope.of(context).unfocus();
      Future.microtask(() {
        if (mounted) Navigator.of(context).pop(saleData);
      });
    }
  }
}
