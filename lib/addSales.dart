import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'inventory_service.dart';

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
  String weightUnit = "kg";

  final TextEditingController priceController = TextEditingController();
  final TextEditingController kiloController = TextEditingController();

  double _currentMarketPrice = 0.0;
  double _goodMarketPrice = 0.0;
  double _badMarketPrice = 0.0;
  bool isKiloError = false;
  bool isPriceError = false;
  String? kiloErrorText;
  String? priceErrorText;
  String selectedQuality = "High Grade"; // Default to "High Grade" for better UX, can be changed to "Low Grade" if preferred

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
    if (widget.existingSale != null) {
      // Load existing quality if editing
      selectedQuality =
          widget.existingSale!['quality'] ?? "High Grade"; // [cite: 6, 11]
    }
  }

  Future<void> _loadMarketPrice() async {
    final prefs = await SharedPreferences.getInstance();
    final savedPrice = prefs.getString('market_price') ?? "0";
    setState(() {
      _goodMarketPrice =
          double.tryParse(prefs.getString('market_price_good') ?? '0.0') ?? 0.0;
      _badMarketPrice =
          double.tryParse(prefs.getString('market_price_bad') ?? '0.0') ?? 0.0;
    });
  }

  void _calculatePrice() {
    if (kiloController.text.isEmpty) return;

    final weight = double.tryParse(kiloController.text) ?? 0.0;

    // 🌟 Dynamic pricing selection check based on quality state
    final String selectedQualityLower = selectedQuality.toLowerCase();
    double dynamicRate = _goodMarketPrice; // standard default

    if (selectedQualityLower.contains('bad') ||
        selectedQualityLower.contains('Low Grade'.toLowerCase())) {
      dynamicRate = _badMarketPrice;
    } else {
      dynamicRate = _goodMarketPrice;
    }

    // Final computation considering metric conversion
    final total = weightUnit == "g"
        ? (weight / 1000) * dynamicRate
        : weight * dynamicRate;

    if (widget.existingSale == null) {
      priceController.text =
          total.toStringAsFixed(0); // auto-fills the price input text box!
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
  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      elevation: 0,
      backgroundColor: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Modern Header [cite: 19, 20]
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "add_sales".tr(),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2D2D2D),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                    style:
                        IconButton.styleFrom(backgroundColor: Colors.grey[100]),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Quality Selector
              const Text("Quality",
                  style: TextStyle(
                      fontWeight: FontWeight.w600, color: Colors.grey)),
              const SizedBox(height: 10),
              Row(
                children: [
                  // Light Tan/Peach for Good
                  _buildModernQualityBtn("High Grade", const Color(0xFFDAAB80)),
                  const SizedBox(width: 12),
                  // Dark Coffee Brown for Bad
                  _buildModernQualityBtn("Low Grade", const Color(0xFF573826)),
                ],
              ),
              const SizedBox(height: 20),

              // Date Selection [cite: 22, 24]
              Row(
                children: [
                  _buildModernDropdown("Month", selectedMonth, 12,
                      (v) => setState(() => selectedMonth = v!)),
                  const SizedBox(width: 12),
                  _buildModernDropdown("Day", selectedDate, 31,
                      (v) => setState(() => selectedDate = v!)),
                ],
              ),
              const SizedBox(height: 20),


_buildWeightFieldWithToggle(),

const SizedBox(height: 16),
_buildModernField(
  label: "Price",
  controller: priceController,
  icon: Icons.payments_outlined,
  suffix: "PHP",
  isError: isPriceError,      // New
  errorText: priceErrorText,  // New
),
              const SizedBox(height: 32),

              // Modern Action Button [cite: 30, 31]
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: _validateAndSave,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFC9B7AB),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    elevation: 0,
                  ),
                  child: Text("save".tr(),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

 Widget _buildModernQualityBtn(String label, Color brandColor) {
    bool isSelected = selectedQuality == label;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => selectedQuality = label),
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              // Border turns into the brandColor when selected
              color: isSelected ? brandColor : Colors.grey[200]!,
              width: 2,
            ),
          ),
          child: Row(
            children: [
              // The Dot from your image
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: isSelected ? brandColor : Colors.grey[300],
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                label.tr(),
                style: TextStyle(
                  // Text also matches the brandColor when selected
                  color: isSelected ? brandColor : Colors.grey[500],
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModernField({
  required String label,
  required TextEditingController controller,
  required IconData icon,
  required String suffix,
  required bool isError,   // Pass the error state
  String? errorText,       // Pass the error message
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.grey)),
      const SizedBox(height: 8),
      Container(
        decoration: BoxDecoration(
          color: Colors.grey[100],
          borderRadius: BorderRadius.circular(12),
          // Change border color to red if there is an error
          border: Border.all(
            color: isError ? Colors.red : Colors.transparent, 
            width: 1.5,
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Icon(icon, size: 20, color: isError ? Colors.red : Colors.grey[600]),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                  ],
                decoration: const InputDecoration(
                  border: InputBorder.none, 
                  hintText: "0",
                ),
              ),
            ),
            Text(suffix, style: TextStyle(
              fontWeight: FontWeight.bold, 
              color: isError ? Colors.red : const Color(0xFF573826)
            )),
          ],
        ),
      ),
      // Show the error text below the field if it exists 
      if (isError && errorText != null)
        Padding(
          padding: const EdgeInsets.only(top: 4, left: 4),
          child: Text(
            errorText,
            style: const TextStyle(color: Colors.red, fontSize: 12),
          ),
        ),
    ],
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

  Widget _buildQualityOption(String quality) {
    bool isSelected = selectedQuality == quality;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => selectedQuality = quality),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF573826) : Colors.transparent,
            border: Border.all(color: const Color(0xFF573826)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            quality.tr(),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isSelected ? Colors.white : const Color(0xFF573826),
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModernDropdown(
      String label, int value, int count, ValueChanged<int?> onChanged) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontWeight: FontWeight.w600, color: Colors.grey)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.circular(12),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: value,
                isExpanded: true,
                icon: const Icon(Icons.keyboard_arrow_down_rounded),
                items: List.generate(
                  count,
                  (i) => DropdownMenuItem(
                    value: i + 1,
                    child: Text((i + 1).toString().padLeft(2, '0')),
                  ),
                ),
                onChanged: onChanged,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _validateAndSave() {
    setState(() {
      // Check if fields are empty
      isKiloError = kiloController.text.isEmpty;
      isPriceError = priceController.text.isEmpty;

      // Set the specific error text
      kiloErrorText = isKiloError ? "Please enter weight" : null;
      priceErrorText = isPriceError ? "Please enter price" : null;
    });

    // Stop the save process if there is an error [cite: 43]
    if (isKiloError || isPriceError) return;

    final double weightValue = double.tryParse(kiloController.text) ?? 0.0;
    // If unit is grams, divide by 1000 to get kg equivalent
    final double inputtedWeightInKg =
        weightUnit == "g" ? (weightValue / 1000.0) : weightValue;

    final String weight = kiloController.text;

    final inventory = InventoryService.instance;
    double maxAvailableWeight = 0.0;

    if (selectedQuality == "High Grade") {
      maxAvailableWeight = inventory.availableGoodWeightKg;
    } else {
      maxAvailableWeight = inventory.availableLowWeightKg;
    }

    if (inputtedWeightInKg > maxAvailableWeight) {
      setState(() {
        isKiloError = true;
        // Nice readable error warning the user of specific constraints
        kiloErrorText =
            "Insufficient stock! Only ${maxAvailableWeight.toStringAsFixed(1)}kg available.";
      });
      return; // Stop the code right here so it doesn't close or update!
    }

    final formattedMonth = selectedMonth.toString().padLeft(2, '0');
    final formattedDate = selectedDate.toString().padLeft(2, '0');
    final now = DateTime.now();

    final saleData = {
      "date": "$yearToUse-$formattedMonth-$formattedDate",
      "quality": selectedQuality,
      "time": widget.existingSale?['time'] ??
          "${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}",
      "kilo": weight.toString(),
      "price": priceController.text,
      'unit': weightUnit,
      "id": widget.existingSale?['id'] ?? now.millisecondsSinceEpoch.toString(),
    };

    if (mounted) {
      FocusScope.of(context).unfocus();
      Future.microtask(() {
        if (mounted) Navigator.of(context).pop(saleData);
      });
    }
  }

  Widget _buildWeightFieldWithToggle() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("Weight",
            style: TextStyle(fontWeight: FontWeight.w600, color: Colors.grey)),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.grey[100],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: isKiloError ? Colors.red : Colors.transparent,
                width: 1.5),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Icon(Icons.scale_outlined,
                  size: 20, color: isKiloError ? Colors.red : Colors.grey[600]),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: kiloController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                      border: InputBorder.none, hintText: "0.00"),
                ),
              ),
              // Clickable Toggle Unit
              GestureDetector(
                onTap: () {
                  setState(() {
                    weightUnit = weightUnit == "kg" ? "g" : "kg";
                    _calculatePrice(); // Now runs safely inside the setState block
                  });
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF573826).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    weightUnit,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, color: Color(0xFF573826)),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (isKiloError)
          Text(kiloErrorText ?? "",
              style: const TextStyle(color: Colors.red, fontSize: 12)),
      ],
    );
  }
}
