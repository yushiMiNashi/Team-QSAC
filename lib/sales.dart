import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:easy_localization/easy_localization.dart';
import 'dart:io';
import 'package:csv/csv.dart';
// import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;

// --- App Screens ---
import 'home.dart';
import 'logs.dart';
import 'settings.dart';
import 'addSales.dart';
import 'salesGraph.dart';
import 'bean_metrics_widgets.dart'; // Add this line
import 'inventory_service.dart';

// ======================================================
// 1. DATA STORAGE CLASS (Singleton)
// ======================================================
class SalesStorage {
  static final SalesStorage _instance = SalesStorage._internal();
  factory SalesStorage() => _instance;
  SalesStorage._internal();

  final List<Map<String, String>> salesList = [];

  Future<void> loadSales() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString('sales_list');
    if (data != null) {
      final List<dynamic> jsonList = jsonDecode(data);
      salesList.clear();
      salesList.addAll(jsonList.map((e) => Map<String, String>.from(e)));
    }
  }

  Future<void> saveSales() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('sales_list', jsonEncode(salesList));
  }
}

// ======================================================
// 2. HELPER FUNCTIONS
// ======================================================

List<String> getLocalizedMonths(BuildContext context) {
  return List.generate(12, (i) => tr('months.${i + 1}', context: context));
}

String getMonthYearKey(BuildContext context, DateTime date) {
  final months = getLocalizedMonths(context);
  final monthName = months[date.month - 1];
  return "$monthName ${date.year}";
}

// Group Sales Logic
Map<String, List<Map<String, String>>> _groupSalesByMonthYear(
  BuildContext context,
  List<Map<String, String>> salesList,
) {
  // Sort by date descending (Newest first)
  salesList.sort((a, b) {
    final dateA = DateTime.tryParse(a['date'] ?? "") ?? DateTime(1900);
    final dateB = DateTime.tryParse(b['date'] ?? "") ?? DateTime(1900);
    return dateB.compareTo(dateA);
  });

  final Map<String, List<Map<String, String>>> grouped = {};
  final months = getLocalizedMonths(context);

  for (var sale in salesList) {
    try {
      final date = DateTime.parse(sale['date']!);
      final key = getMonthYearKey(context, date);

      grouped.putIfAbsent(key, () => []);
      grouped[key]!.add(sale);
    } catch (_) {
      // Skip invalid entries
    }
  }

  // Sort keys (Month-Year) descending
  final sortedKeys = grouped.keys.toList()
    ..sort((a, b) {
      final yearA = int.tryParse(a.split(' ').last) ?? 0;
      final yearB = int.tryParse(b.split(' ').last) ?? 0;
      if (yearA != yearB) return yearB.compareTo(yearA);

      final monthIndexA = months.indexOf(a.split(' ').first);
      final monthIndexB = months.indexOf(b.split(' ').first);
      return monthIndexB.compareTo(monthIndexA);
    });

  return {for (var k in sortedKeys) k: grouped[k]!};
}

// ======================================================
// 3. MAIN WIDGET: SalesPage
// ======================================================

class SalesPage extends StatefulWidget {
  final bool openAddDialog;
  const SalesPage({super.key, this.openAddDialog = false});

  @override
  State<SalesPage> createState() => _SalesPageState();
}

class _SalesPageState extends State<SalesPage> {
  bool get isDateFiltered =>
      _selectedYear != null ||
      _selectedMonth != null ||
      (_startDate != null && _endDate != null);

  bool get isAnyFilterActive =>
      (isDateFiltered || _selectedQuality != null) &&
      !_isCompareMode; // Updated to respect comparison exclusivity
  // --- State Variables ---
  int _selectedIndex = 2;
  final List<Map<String, String>> _salesList = SalesStorage().salesList;
  List<Map<String, String>> _filteredSales = [];

  DateTime? _startDate;
  DateTime? _endDate;

  String? _selectedQuality;
  String? _selectedMonth;
  String? _selectedYear;

  bool _isCompareMode = false;
  String? _compareMonthA; // e.g. "05-2026"
  String? _compareMonthB; // e.g. "06-2026"

  // Inside _AddSalesDialogState
  int selectedMonth = DateTime.now().month;
  int selectedDate = DateTime.now().day;
  int selectedYear = DateTime.now().year; // Rename or use this for selection

  final List<String> _availableYears = ["2026"]; // Add yours here
  final List<String> _monthNames = [
    "January",
    "February",
    "March",
    "April",
    "May",
    "June",
    "July",
    "August",
    "September",
    "October",
    "November",
    "December"
  ];

  // // Filters
  // String? _selectedMonth;
  // String? _selectedYear;
  List<String> years = [];

  // --- Helpers ---
  List<String> get months => List.generate(
      12, (i) => tr('months.${i + 1}')); // Fetch current localized months

  List<String> get _availableMonthKeys {
    if (_salesList.isEmpty) return [];
    final keys = _salesList
        .map((sale) {
          final dateStr = sale['date'];
          if (dateStr == null) return "";
          final d = DateTime.tryParse(dateStr);
          if (d == null) return "";
          return "${d.month.toString().padLeft(2, '0')}-${d.year}";
        })
        .where((element) => element.isNotEmpty)
        .toSet()
        .toList();

    keys.sort((a, b) {
      final aParts = a.split('-');
      final bParts = b.split('-');
      final aDate = DateTime(int.parse(aParts[1]), int.parse(aParts[0]));
      final bDate = DateTime(int.parse(bParts[1]), int.parse(bParts[0]));
      return bDate.compareTo(aDate); // Descending order
    });
    return keys;
  }

  // --- Lifecycle ---
  @override
  void initState() {
    super.initState();
    InventoryService.instance.refreshInventory();

    _filteredSales = List.from(SalesStorage().salesList);

    // Extract available years
    final existingYears = _salesList
        .map((sale) => DateTime.parse(sale['date']!).year.toString())
        .toSet()
        .toList();
    existingYears.sort((a, b) => b.compareTo(a));
    years = existingYears;

    // Auto-open add dialog if requested (e.g. from Quick Actions)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.openAddDialog) {
        _openAddDialog();
      }
    });
  }

  // --- Logic: Add / Delete / Filter ---
  Future<void> _openAddDialog() async {
    final result = await showDialog<Map<String, String>>(
      context: context,
      barrierDismissible: true,
      builder: (context) => const AddSalesDialog(),
    );

    if (result != null) {
      setState(() {
        // Only insert it once!
        SalesStorage().salesList.insert(0, result);

        // Update list immediately if no filter is active
        if (_selectedMonth == null && _selectedYear == null) {
          _filteredSales.insert(0, result);
        } else {
          _applyFilter();
        }

        // Add new year if needed
        final year = DateTime.parse(result['date']!).year.toString();
        if (!years.contains(year)) {
          years.add(year);
          years.sort((a, b) => b.compareTo(a));
        }
      });
      // Saves the updated central storage to the device
      await SalesStorage().saveSales();

      try {
        final double weightValue =
            double.tryParse(result['kilo'] ?? '0') ?? 0.0;
        final String unit = result['unit'] ?? 'kg';
        final String quality = result['quality'] ?? 'High Grade';
        final String saleId =
            result['id'] ?? DateTime.now().millisecondsSinceEpoch.toString();

        // Standardize measurement unit to KG for our database tracking ledger
        final double weightInKg =
            unit == 'g' ? (weightValue / 1000.0) : weightValue;

        // Convert readable UI quality selections to match our database grade keys
        String dbGrade = (quality == "High Grade") ? "good" : "low";

        // Save the transaction log with a NEGATIVE weight change to reduce inventory
        await InventoryService.instance.addInventoryLog(
          grade: dbGrade,
          weightChange: -weightInKg, // Negative marks deduction!
          actionType: 'sale_deduction',
          referenceId: 'sale_$saleId',
        );
        print("✅ Inventory deducted successfully");
      } catch (e) {
        debugPrint("Failed to deduct bean inventory for this sale: $e");
      } finally {
        await InventoryService.instance.refreshInventory(); // ✅ always runs
      }
    }
  }

  Future<bool> _showDeleteDialog(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        icon: const Icon(
          Icons.delete_forever_outlined,
          color: Colors.red,
          size: 40,
        ),
        title: Text(
          "delete_confirm_msg".tr(), // Fixed key name
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15),
        ),
        actionsAlignment: MainAxisAlignment.spaceEvenly,
        actions: [
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Colors.grey),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            ),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              "cancel".tr(),
              style: const TextStyle(color: Colors.black54),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFc82729),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text("delete".tr()),
          ),
        ],
      ),
    );

    return result ?? false;
  }

  void _applyFilter() {
    if (_isCompareMode) return;
    setState(() {
      _filteredSales = SalesStorage().salesList.where((sale) {
        final dateStr = sale['date'];
        if (dateStr == null) return false;
        final saleDate = DateTime.tryParse(dateStr);
        if (saleDate == null) return false;

        bool matchesDate = true;

        // 1. ADD THIS: Check for Custom Date Range
        if (_startDate != null && _endDate != null) {
          // Normalize to midnight for fair comparison
          final start =
              DateTime(_startDate!.year, _startDate!.month, _startDate!.day);
          final end = DateTime(
              _endDate!.year, _endDate!.month, _endDate!.day, 23, 59, 59);

          if (saleDate.isBefore(start) || saleDate.isAfter(end)) {
            matchesDate = false;
          }
        }
        // 2. Only check Month/Year if NO custom range is active
        else if (_selectedMonth != null || _selectedYear != null) {
          if (_selectedYear != null &&
              saleDate.year.toString() != _selectedYear) {
            matchesDate = false;
          }
          if (_selectedMonth != null) {
            int monthIdx = _monthNames.indexOf(_selectedMonth!) + 1;
            if (saleDate.month != monthIdx) {
              matchesDate = false;
            }
          }
        }

        // 3. Quality Filter
        bool matchesQuality = true;
        if (_selectedQuality != null) {
          matchesQuality = sale['quality'] == _selectedQuality;
        }

        return matchesDate && matchesQuality;
      }).toList();
    });
  }

  // --- Navigation Logic ---
  void _onItemTapped(int index) async {
    if (index == 2) return; // Already on Sales

    if (index == 0) {
      final prefs = await SharedPreferences.getInstance();
      final marketPrice = prefs.getString('market_price') ?? "0";
      await Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (_, __, ___) =>
              HomePage(title: 'QSAC', initialMarketPrice: marketPrice),
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
      );
    } else if (index == 1) {
      await Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const LogsPage(),
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
      );
    } else if (index == 3) {
      final prefs = await SharedPreferences.getInstance();
      final marketPrice = prefs.getString('market_price') ?? "0";
      final notificationsEnabled =
          prefs.getBool('notifications_enabled') ?? false;
      await Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => SettingsPage(
            initialMarketPrice: marketPrice,
            notificationsEnabled: notificationsEnabled,
          ),
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
      );
    }

    if (mounted) setState(() => _selectedIndex = index);
  }

  // --- UI Build ---
  @override
  Widget build(BuildContext context) {
    final List<Map<String, String>> displayedSales = _filteredSales;

    final groupedSales = _groupSalesByMonthYear(context, displayedSales);

    double totalSales = _filteredSales.fold(
        0, (sum, item) => sum + (double.tryParse(item['price'] ?? '0') ?? 0));

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: const Color(0xFFe9e7e8),

      // AppBar
      appBar: AppBar(
        backgroundColor: const Color(0xFF3f2e26),
        automaticallyImplyLeading: false,
        flexibleSpace: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text('sales_title'.tr(),
                  style: const TextStyle(color: Colors.white, fontSize: 18)),
            ],
          ),
        ),
      ),

      // Body
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          // NO padding here
          children: [
            const SizedBox(height: 15),
            // --- Section 1: Graph & Metrics (Needs Padding) ---
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15.0),
              child: Column(
                children: [
                  SalesGraphWidget(
                    salesList: _isCompareMode
                        ? SalesStorage().salesList
                        : _filteredSales,
                    maxY: 5000,
                    compareMonthA:
                        _compareMonthA, // Make sure to add these fields into SalesGraphWidget
                    compareMonthB:
                        _compareMonthB, // exactly how SortingGraphWidget processes them
                  ),
                  const SizedBox(height: 15),
                  ListenableBuilder(
                    listenable: InventoryService.instance,
                    builder: (context, child) {
                      final inv = InventoryService.instance;

                      return BeanMetricsSection(
                        // 1. Pass the live calculated weights (Formatted to 1 decimal place)
                        goodWeight:
                            inv.availableGoodWeightKg.toStringAsFixed(1),
                        badWeight: inv.availableLowWeightKg.toStringAsFixed(1),
                      );
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 15),

            // --- Section 2: FULL WIDTH TOTAL SALES (No outer padding) ---
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 25),
              decoration: const BoxDecoration(
                color: Colors.white,
                // No border radius so it hits the corners flat
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "total_sales_label".tr(),
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        totalSales.toStringAsFixed(0).replaceAllMapped(
                            RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
                            (Match m) => '${m[1]},'),
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(width: 8),
                      const Text("PHP",
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 15),

            // --- NEW: Filter and Quality Buttons (Row) ---
            // --- NEW: Logs-Style Filter and Quality Row ---
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15.0),
              child: Column(
                children: [
                  _buildCompareButton(), // Add Comparison Toggle UI
                  const SizedBox(height: 10),

                  // Mutually exclusive switch control
                  if (!_isCompareMode)
                    Row(
                      children: [
                        Expanded(
                          child: _buildFilterButton(
                            label: _selectedMonth ??
                                _selectedYear ??
                                "filter".tr(),
                            isActive: isDateFiltered,
                            icon: Icons.tune_rounded,
                            onTap: () => _showFilterOptions(context),
                            onClear: () {
                              setState(() {
                                _selectedYear = null;
                                _selectedMonth = null;
                                _startDate = null;
                                _endDate = null;
                                _applyFilter();
                              });
                            },
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Container(
                              width: 1.3,
                              height: 25,
                              color: Colors.grey.withOpacity(0.3)),
                        ),
                        Expanded(
                          child: _buildFilterButton(
                            label: _selectedQuality ?? "quality".tr(),
                            isActive: _selectedQuality != null,
                            icon: Icons.grain_rounded,
                            onTap: () => _showQualityOptions(context),
                            onClear: () {
                              setState(() {
                                _selectedQuality = null;
                                _applyFilter();
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                  if (_isCompareMode)
                    _buildComparisonCard(), // Add Comparison Summary View
                ],
              ),
            ),

            const SizedBox(height: 15),

// Add a divider if you want it to look exactly like the image
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15),
              child: Divider(
                color: Colors.grey.withOpacity(0.2),
                thickness: 1.4,
                height: 1,
              ),
            ),

            const SizedBox(height: 15),

            _buildRecordCountRow(displayedSales.length),

            const SizedBox(height: 15),

            // --- Section 3: Sales List (Needs Padding) ---
            Padding(
              padding: const EdgeInsets.all(0),
              child: groupedSales.isEmpty
                  ? const Text("No sales data")
                  : Column(
                      children: groupedSales.entries.map((entry) {
                        final monthYear = entry.key;
                        final sales = entry.value;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 24.0),
                              child: Text(
                                monthYear, // Your variable for the "May 2026" text
                                style: const TextStyle(
                                  fontSize: 14,
                                  // fontWeight: FontWeight.bold,
                                  color: Colors
                                      .black54, // Or whatever color style you are using
                                ),
                              ),
                            ),
                            ...sales
                                .map((sale) => _buildSaleCard(sale))
                                .toList(),
                          ],
                        );
                      }).toList(),
                    ),
            ),
          ],
        ),
      ),

      // Bottom Nav
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor: const Color(0xFFE9DFD5),
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
        selectedItemColor: const Color(0xFF573826),
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed,
        iconSize: 27,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(
              icon: Icon(Icons.description), label: 'Reports'),
          BottomNavigationBarItem(
              icon: Icon(Icons.attach_money), label: 'Sales'),
          BottomNavigationBarItem(
              icon: Icon(Icons.settings), label: 'Settings'),
        ],
        elevation: 5,
      ),

      // Floating Action Button
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 100),
        child: FloatingActionButton(
          onPressed: _openAddDialog,
          backgroundColor: const Color(0xFF573826),
          child: const Icon(Icons.add, color: Colors.white),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endDocked,
    );
  }

  Widget _buildCompareButton() {
    return InkWell(
      onTap: _isCompareMode
          ? () {
              setState(() {
                _isCompareMode = false;
                _compareMonthA = null;
                _compareMonthB = null;
              });
              _applyFilter();
            }
          : () => _showCompareModal(),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: _isCompareMode ? const Color(0xFF3f2e26) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFF3f2e26).withOpacity(0.15)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _isCompareMode
                  ? Icons.close_rounded
                  : Icons.compare_arrows_rounded,
              size: 18,
              color: _isCompareMode ? Colors.white : const Color(0xFF3f2e26),
            ),
            const SizedBox(width: 8),
            Text(
              _isCompareMode
                  ? "${_keyToDisplayLabel(_compareMonthA!)} vs ${_keyToDisplayLabel(_compareMonthB!)}"
                  : "compare_months".tr(),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: _isCompareMode ? Colors.white : const Color(0xFF3f2e26),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showCompareModal() {
    String? tempA = _compareMonthA;
    String? tempB = _compareMonthB;
    final keys = _availableMonthKeys;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            bool canApply = tempA != null && tempB != null && tempA != tempB;
            return SafeArea(
              child: Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8F8F8),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 40,
                      height: 5,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    const SizedBox(height: 15),
                    Text(
                      "compare_months".tr(),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF3f2e26),
                      ),
                    ),
                    const SizedBox(height: 20),
                    _buildMonthPickerDropdown(
                      label: "month_a".tr(),
                      value: tempA,
                      keys: keys,
                      onChanged: (val) => setModalState(() => tempA = val),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Expanded(child: Divider()),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text("vs",
                              style: TextStyle(
                                  color: Colors.grey.shade500,
                                  fontWeight: FontWeight.bold)),
                        ),
                        const Expanded(child: Divider()),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildMonthPickerDropdown(
                      label: "month_b".tr(),
                      value: tempB,
                      keys: keys,
                      onChanged: (val) => setModalState(() => tempB = val),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: canApply
                              ? const Color(0xFF3f2e26)
                              : Colors.grey[300],
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15)),
                          elevation: 0,
                        ),
                        onPressed: canApply
                            ? () {
                                setState(() {
                                  _isCompareMode = true;
                                  _compareMonthA = tempA;
                                  _compareMonthB = tempB;
                                  // Clear normal filter views
                                  _selectedYear = null;
                                  _selectedMonth = null;
                                  _startDate = null;
                                  _endDate = null;
                                  _selectedQuality = null;
                                });
                                Navigator.pop(context);
                              }
                            : null,
                        child: Text(
                          "compare_months".tr(),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: canApply ? Colors.white : Colors.grey[600],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildMonthPickerDropdown({
    required String label,
    required String? value,
    required List<String> keys,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF3f2e26).withOpacity(0.12)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,
          hint: Text(label,
              style: TextStyle(color: Colors.grey.shade400, fontSize: 15)),
          value: value,
          icon: const Icon(Icons.keyboard_arrow_down_rounded,
              color: Color(0xFF3f2e26)),
          items: keys
              .map((key) => DropdownMenuItem(
                    value: key,
                    child: Text(
                      _keyToDisplayLabel(key),
                      style: const TextStyle(
                          color: Color(0xFF3f2e26),
                          fontWeight: FontWeight.w600),
                    ),
                  ))
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _buildComparisonCard() {
    if (_compareMonthA == null || _compareMonthB == null) {
      return const SizedBox();
    }

    final totalsA = _getMonthTotals(_compareMonthA!);
    final totalsB = _getMonthTotals(_compareMonthB!);

    final formatter = NumberFormat('#,##0', 'en_PH');

    String fmt(double value) {
      // If value is large, assume grams
      if (value >= 100) {
        final kg = value / 1000;

        return kg % 1 == 0
            ? '${kg.toStringAsFixed(0)} kg'
            : '${kg.toStringAsFixed(1)} kg';
      }

      // Otherwise assume already kilograms
      if (value < 1) {
        return '${(value * 1000).toStringAsFixed(0)} g';
      }

      return value % 1 == 0
          ? '${value.toStringAsFixed(0)} kg'
          : '${value.toStringAsFixed(1)} kg';
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF3f2e26).withOpacity(0.08),
        ),
      ),
      child: Column(
        children: [
          // ── Month Headers ──
          Container(
            decoration: const BoxDecoration(
              color: Color(0xFF3f2e26),
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(12),
              ),
            ),
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _keyToDisplayLabel(_compareMonthA!),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
                Container(
                  width: 1,
                  height: 20,
                  color: Colors.white24,
                ),
                Expanded(
                  child: Text(
                    _keyToDisplayLabel(_compareMonthB!),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── High Grade ──
          _buildGradeLabel(
            color: const Color(0xFFD9A780),
            label: "high_grade".tr(),
          ),

          _buildValueRow(
            leftWeight: fmt(totalsA['good']!),
            leftValue: "₱${formatter.format(totalsA['goodValue']!)}",
            rightWeight: fmt(totalsB['good']!),
            rightValue: "₱${formatter.format(totalsB['goodValue']!)}",
          ),

          Divider(
            height: 1,
            thickness: 1,
            color: const Color(0xFFF0F0F0),
          ),

          // ── Low Grade ──
          _buildGradeLabel(
            color: const Color(0xFF5D3E2E),
            label: "low_grade".tr(),
          ),

          _buildValueRow(
            leftWeight: fmt(totalsA['low']!),
            leftValue: "₱${formatter.format(totalsA['lowValue']!)}",
            rightWeight: fmt(totalsB['low']!),
            rightValue: "₱${formatter.format(totalsB['lowValue']!)}",
          ),

          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildGradeLabel({
    required Color color,
    required String label,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: Row(
        children: [
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            label,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1A1A1A),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildValueRow({
    required String leftWeight,
    required String leftValue,
    required String rightWeight,
    required String rightValue,
  }) {
    Widget cell(String weight, String value) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFFF8F9FA),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "total_weight_label".tr(),
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade400,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  weight,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1A1A1A),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  "total_value_label".tr(),
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade400,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF347A5C),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        cell(leftWeight, leftValue),
        cell(rightWeight, rightValue),
      ],
    );
  }

  Widget _buildSaleCard(Map<String, String> sale) {
    // Read the stored unit from data map; default to 'kg' if it doesn't exist
    final String unit = sale['unit'] ?? 'kg';
    final String weight = "${sale['kilo'] ?? '0'} $unit";

    final String price = sale['price'] ?? '0';
    final String timeStr = sale['time'] ?? '';
    final String quality = sale['quality'] ?? 'Standard';

    String dateFormatted = '';
    try {
      if (sale['date'] != null) {
        dateFormatted =
            DateFormat('MM/dd/yyyy').format(DateTime.parse(sale['date']!));
      }
    } catch (_) {
      dateFormatted = sale['date'] ?? '';
    }

    String subtitle = dateFormatted;
    if (timeStr.isNotEmpty) subtitle += " $timeStr";

    // --- Colors from Image ---
    Color badgeBgColor = const Color(0xFFC9B7AB);
    Color badgeTextColor = Colors.white;
    final String lowQuality = quality.toLowerCase();

    if (lowQuality.contains('good') ||
        lowQuality.contains('High Grade'.toLowerCase())) {
      badgeBgColor = const Color(0xFFD3A280);
      badgeTextColor = Colors.white;
    } else if (lowQuality.contains('bad') ||
        lowQuality.contains('Low Grade'.toLowerCase())) {
      badgeBgColor = const Color(0xFF4A3325);
      badgeTextColor = Colors.white;
    }

    // Wrap with Padding instead of Container margin to separate edge-to-edge items
    return Padding(
      padding: const EdgeInsets.only(
          bottom: 10.0), // <--- This creates the clean gap between cards
      child: Slidable(
        key: ValueKey(sale['date']! + (sale['time'] ?? "")),
        endActionPane: ActionPane(
          motion: const DrawerMotion(),
          extentRatio: 0.4,
          children: [
            SlidableAction(
              onPressed: (context) => _openEditDialog(sale),
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
              icon: Icons.edit,
            ),
            SlidableAction(
              onPressed: (context) => _handleDelete(sale),
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              icon: Icons.delete,
            ),
          ],
        ),
        child: Container(
          width: double.infinity,
          color: Colors.white, // Spans flawlessly edge-to-edge
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: 24), // Inner text padding
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Timestamp
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.black38,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 5),

                Divider(
                  color: Colors.grey.withOpacity(0.2),
                  thickness: 1.4,
                  height: 1,
                ),

                const SizedBox(height: 10),

                // Core Metrics Row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // 1. Weight Display
                    Expanded(
                      flex: 3,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          weight,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),
                      ),
                    ),

                    // 2. Custom Pill Quality Badge
                    Expanded(
                      flex: 4,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 5),
                          decoration: BoxDecoration(
                            color: badgeBgColor,
                            borderRadius: BorderRadius.circular(100),
                          ),
                          child: Text(
                            quality,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: badgeTextColor,
                            ),
                          ),
                        ),
                      ),
                    ),

                    // 3. Price Layout
                    Expanded(
                      flex: 3,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              price,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Text(
                              "PHP",
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- Helper: Open Edit Dialog ---
  Future<void> _openEditDialog(Map<String, String> sale) async {
    final result = await showDialog<Map<String, String>>(
      context: context,
      barrierDismissible: true,
      builder: (context) => AddSalesDialog(existingSale: sale),
    );

    if (result != null) {
      final masterList = SalesStorage().salesList;
      final index =
          masterList.indexWhere((element) => element['id'] == sale['id']);

      if (index != -1) {
        setState(() {
          // 1. Update the master storage
          masterList[index] = result;

          // 2. Recalculate filters so the layout redraws cleanly
          _applyFilter();
        });

        // 3. Save everything permanently to the device
        await SalesStorage().saveSales();
      }
    }
  }

// --- Helper: Handle Delete ---
  Future<void> _handleDelete(Map<String, String> sale) async {
    final confirm = await _showDeleteDialog(context); // [cite: 121]
    if (confirm) {
      setState(() {
        SalesStorage().salesList.removeWhere(
            (element) => element['id'] == sale['id']); // [cite: 123, 126]
        _applyFilter(); // [cite: 127]
      });
      await SalesStorage().saveSales(); // [cite: 128]

      try {
        final double weightValue = double.tryParse(sale['kilo'] ?? '0') ?? 0.0;
        final String unit = sale['unit'] ?? 'kg';
        final String quality = sale['quality'] ?? 'High Grade';
        final String saleId = sale['id'] ?? '';

        final double weightInKg =
            unit == 'g' ? (weightValue / 1000.0) : weightValue;
        final String dbGrade = (quality == 'High Grade') ? 'good' : 'low';

        await InventoryService.instance.addInventoryLog(
          grade: dbGrade,
          weightChange: weightInKg, // ✅ Positive = restoring stock
          actionType: 'sale_reversal',
          referenceId: 'reversal_sale_$saleId',
        );
      } catch (e) {
        debugPrint("Failed to reverse inventory for deleted sale: $e");
      } finally {
        await InventoryService.instance.refreshInventory(); // ✅ ADD THIS
      }
    }
  }

// Helper method to convert "MM-YYYY" keys into localized display formats like "Mayo 2026"
  String _keyToDisplayLabel(String key) {
    final parts = key.split('-');
    final month = int.parse(parts[0]);
    final year = parts[1];
    return "${tr('months.$month')} $year";
  }

  // Calculate high grade weight, low grade weight, and estimated value totals for a specified month key
  Map<String, double> _getMonthTotals(String monthKey) {
    final parts = monthKey.split('-');
    final month = int.parse(parts[0]);
    final year = int.parse(parts[1]);

    final matched = _salesList.where((sale) {
      final dateStr = sale['date'];
      if (dateStr == null) return false;

      final d = DateTime.tryParse(dateStr);
      if (d == null) return false;

      return d.month == month && d.year == year;
    }).toList();

    double highWeight = 0;
    double lowWeight = 0;

    double highValue = 0;
    double lowValue = 0;

    for (var sale in matched) {
      final weight = double.tryParse(sale['kilo'] ?? '0') ?? 0.0;

      final price = double.tryParse(sale['price'] ?? '0') ?? 0.0;

      final quality = sale['quality'] ?? 'High Grade';

      if (quality == 'High Grade') {
        highWeight += weight;
        highValue += price;
      } else {
        lowWeight += weight;
        lowValue += price;
      }
    }

    return {
      'good': highWeight,
      'low': lowWeight,
      'goodValue': highValue,
      'lowValue': lowValue,
    };
  }

  void _showFilterOptions(BuildContext context) {
    int currentPage = 0;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            void goToPage(int pageIndex) {
              setModalState(() {
                currentPage = pageIndex;
              });
            }

            Widget _getActivePage() {
              switch (currentPage) {
                case 0:
                  return _buildMainMenu(goToPage);
                case 1:
                  return _buildYearSelectionPage(goToPage);
                case 2:
                  return _buildMonthSelectionPage(goToPage);
                case 3:
                  return _buildCustomPickerPage(goToPage, setModalState);
                default:
                  return const SizedBox.shrink();
              }
            }

            final bottomInset = MediaQuery.of(context).viewInsets.bottom;

            return Padding(
              padding: EdgeInsets.only(bottom: bottomInset),
              child: SafeArea(
                child: Container(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8F8F8),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: AnimatedSize(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeInOut,
                        child: _getActivePage(),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildFilterListCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            // Circular Icon Container
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF3f2e26).withOpacity(0.05),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: const Color(0xFF3f2e26), size: 22),
            ),
            const SizedBox(width: 16),
            // Text Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF3f2e26),
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade500,
                    ),
                  ),
                ],
              ),
            ),
            // Arrow Icon
            Icon(Icons.chevron_right_rounded, color: Colors.grey.shade400),
          ],
        ),
      ),
    );
  }

  Widget _buildDateInputCard(
      {required String label, DateTime? date, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: const Color(0xFF3f2e26).withOpacity(0.1)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style:
                        TextStyle(fontSize: 12, color: Colors.grey.shade500)),
                const SizedBox(height: 4),
                Text(
                  date != null
                      ? "${date.month}/${date.day}/${date.year}"
                      : "select_date".tr(),
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Color(0xFF3f2e26)),
                ),
              ],
            ),
            const Icon(Icons.calendar_today_rounded,
                size: 20, color: Color(0xFF3f2e26)),
          ],
        ),
      ),
    );
  }

  void _showQualityOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          decoration: BoxDecoration(
            color: const Color(0xFFF8F8F8),
            borderRadius: BorderRadius.circular(30),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildHandleBar(),
              Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  "filter_by_quality".tr(),
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF3f2e26)),
                ),
              ),

              // GOOD OPTION - Green Circle
              _buildQualityListCard(
                color: const Color(0xFFD9A57E),
                title: "high_grade".tr(),
                subtitle: "show_high_quality_logs".tr(),
                onTap: () {
                  setState(() => _selectedQuality = "High Grade");
                  _applyFilter();
                  Navigator.pop(context);
                },
              ),

              const SizedBox(height: 12),

              // BAD OPTION - Red Circle
              _buildQualityListCard(
                color: const Color(0xFF5D3E2E),
                title: "low_grade".tr(),
                subtitle: "show_low_quality_logs".tr(),
                onTap: () {
                  setState(() => _selectedQuality = "Low Grade");
                  _applyFilter();
                  Navigator.pop(context);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHandleBar() {
    return Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
            color: Colors.grey[300], borderRadius: BorderRadius.circular(10)));
  }

  Widget _buildQualityListCard({
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            // THE COLORED CIRCLE
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                // Optional: adds a very soft glow of the same color
                boxShadow: [
                  BoxShadow(
                    color: color.withOpacity(0.3),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: Color(0xFF3f2e26)),
                  ),
                  Text(subtitle,
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey.shade500)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: Colors.grey.shade400),
          ],
        ),
      ),
    );
  }

  Widget _buildMainMenu(Function(int) goToPage) {
    return Column(
      mainAxisSize: MainAxisSize.min, // Dynamic content wrapping
      children: [
        const SizedBox(height: 0),
        _buildHandleBar(),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 15),
          child: Text(
            "filter_by".tr(),
            style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF3f2e26)),
          ),
        ),
        _buildFilterListCard(
          icon: Icons.calendar_today_rounded,
          title: "Year".tr(),
          subtitle: "filter_by_year".tr(),
          onTap: () => goToPage(1), // Navigates to Year Page
        ),
        const SizedBox(height: 8),
        _buildFilterListCard(
          icon: Icons.calendar_month_rounded,
          title: "month".tr(),
          subtitle: "filter_by_month".tr(),
          onTap: () => goToPage(2), // Navigates to Month Page
        ),
        const SizedBox(height: 8),
        _buildFilterListCard(
          icon: Icons.date_range_rounded,
          title: "custom_range".tr(),
          subtitle: "select_date_range".tr(),
          onTap: () => goToPage(3), // Navigates to Custom Date Range
        ),
      ],
    );
  }

// --- Year Selection Page ---
  Widget _buildYearSelectionPage(Function(int) goToPage) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildSubPageHeader("select_year".tr(), goToPage),
        GridView.builder(
          shrinkWrap: true, // Caps the height to content limit
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            childAspectRatio: 2.2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: _availableYears.length,
          itemBuilder: (context, index) {
            final year = _availableYears[index];
            final isSelected = _selectedYear == year;
            return InkWell(
              onTap: () {
                setState(() {
                  _selectedYear = year;
                  _selectedMonth = null;
                  _startDate = null;
                  _endDate = null;
                });
                _applyFilter();
                Navigator.pop(context);
              },
              borderRadius: BorderRadius.circular(15),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFF3f2e26) : Colors.white,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: isSelected
                        ? const Color(0xFF3f2e26)
                        : Colors.grey.shade200,
                  ),
                ),
                child: Text(
                  year,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isSelected ? Colors.white : const Color(0xFF3f2e26),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

// --- Month Selection Page ---
  Widget _buildMonthSelectionPage(Function(int) goToPage) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildSubPageHeader("select_month".tr(), goToPage),
        GridView.builder(
          shrinkWrap: true, // Caps the height to content limit
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            childAspectRatio: 2.0,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
          ),
          itemCount: _monthNames.length,
          itemBuilder: (context, index) {
            final month = _monthNames[index];
            final isSelected = _selectedMonth == month;
            return InkWell(
              onTap: () {
                setState(() {
                  _selectedMonth = month;
                  _startDate = null;
                  _endDate = null;
                });
                _applyFilter();
                Navigator.pop(context);
              },
              borderRadius: BorderRadius.circular(15),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFF3f2e26) : Colors.white,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: isSelected
                        ? const Color(0xFF3f2e26)
                        : Colors.grey.shade200,
                  ),
                ),
                child: Text(
                  month.substring(0, 3),
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: isSelected ? Colors.white : const Color(0xFF3f2e26),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildCustomPickerPage(
      Function(int) goToPage, StateSetter setModalState) {
    bool canApply = _startDate != null && _endDate != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildSubPageHeader("custom_range".tr(), goToPage),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              _buildDateInputCard(
                label: "start_date".tr(),
                date: _startDate,
                onTap: () async {
                  final DateTime? picked = await showDatePicker(
                    context: context,
                    initialDate: _startDate ?? DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) {
                    setState(() {
                      _startDate = DateTime(
                          picked.year, picked.month, picked.day, 0, 0, 0);
                      _selectedYear = null;
                      _selectedMonth = null;
                    });
                    setModalState(() {});
                  }
                },
              ),
              const SizedBox(height: 15),
              _buildDateInputCard(
                label: "end_date".tr(),
                date: _endDate,
                onTap: () async {
                  final DateTime? picked = await showDatePicker(
                    context: context,
                    initialDate: _endDate ?? DateTime.now(),
                    firstDate: _startDate ?? DateTime(2020),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) {
                    setState(() {
                      _endDate = DateTime(
                          picked.year, picked.month, picked.day, 23, 59, 59);
                    });
                    setModalState(() {});
                  }
                },
              ),
              const SizedBox(height: 24),
              SafeArea(
                top: false,
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          canApply ? const Color(0xFF3f2e26) : Colors.grey[300],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15)),
                      elevation: 0,
                    ),
                    onPressed: canApply
                        ? () {
                            _applyFilter();
                            Navigator.pop(context);
                          }
                        : null,
                    child: Text(
                      "apply_custom_range".tr(),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: canApply ? Colors.white : Colors.grey[600],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSubPageHeader(String title, Function(int) goToPage) {
    return Padding(
      padding: const EdgeInsets.all(15),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
            onPressed: () =>
                goToPage(0), // Returns directly back to menu index 0
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  Widget _buildFilterButton({
    required String label,
    required bool isActive,
    required IconData icon,
    required VoidCallback onTap,
    required VoidCallback onClear,
  }) {
    final activeColor = const Color(0xFF3f2e26);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: isActive ? activeColor : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: activeColor.withOpacity(0.1)),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // MAIN CONTENT (icon + text)
            Row(
              mainAxisAlignment:
                  isActive ? MainAxisAlignment.start : MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: isActive ? Colors.white : activeColor,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: isActive ? TextAlign.start : TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: isActive ? Colors.white : activeColor,
                    ),
                  ),
                ),
              ],
            ),

            // X BUTTON (always pinned right)
            if (isActive)
              Positioned(
                right: 8,
                child: GestureDetector(
                  onTap: onClear,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      size: 14,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecordCountRow(int count) {
    return Container(
      width: double.infinity,
      // Using a very slight off-white or standard white to match your Total Sales bar
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            count == 1
                ? "record_count_single".tr(args: [count.toString()])
                : "record_count_plural".tr(args: [count.toString()]),
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 14,
            ),
          ),
          GestureDetector(
            onTap: _showExportDialog,
            child: Icon(
              Icons.upload_file_outlined,
              color: Colors.grey.shade600,
              size: 25,
            ),
          ),
        ],
      ),
    );
  }

  // 1. Smooth sliding confirmation sheet from the bottom for Sales Page
  Future<void> _showExportDialog() async {
    final confirm = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Visual top anchor bar decoration
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(
                      bottom: 20), // FIXED: Uses .only constructor
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),

                // Icon Header
                const Icon(Icons.upload_file_rounded,
                    color: Color(0xFF3f2e26), size: 45),
                const SizedBox(height: 12),

                // Title
                Text(
                  "export_data".tr(),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF3f2e26),
                  ),
                ),
                const SizedBox(height: 10),

                // Content text description
                Text(
                  "export_data_description".tr(),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: Colors.black54),
                ),
                const SizedBox(height: 24),

                // Navigation choice buttons rows
                Row(
                  children: [
                    // Cancel Option button
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          side: BorderSide(color: Colors.grey.shade300),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => Navigator.pop(context, false),
                        child: Text(
                          "cancel".tr(),
                          style: TextStyle(
                              color: Colors.grey.shade700,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Main execution Brown Export Button
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF3f2e26),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.download_rounded, size: 18),
                        label: Text(
                          "export".tr(),
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        onPressed: () => Navigator.pop(context, true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        );
      },
    );

    if (confirm == true) {
      _exportCsvFile();
    }
  }

  // 2. Writes the sales map entries directly to the local folder pipeline
  Future<void> _exportCsvFile() async {
    try {
      List<List<dynamic>> rows = [];

      // HEADER SETUP FOR SALES
      rows.add([
        "id",
        "date",
        "time",
        "kilo",
        "unit",
        "price",
        "quality",
      ]);

      // DATA MAPPING FOR SALES (Iterates maps instead of classes)
      for (var sale in SalesStorage().salesList) {
        rows.add([
          sale["id"] ?? "",
          sale["date"] ?? "",
          sale["time"] ?? "",
          sale["kilo"] ?? "",
          sale["unit"] ?? "",
          sale["price"] ?? "",
          sale["quality"] ?? "",
        ]);
      }

      final csvData = const ListToCsvConverter().convert(rows);

      // System device file system targeting
      Directory? downloadsDir;
      if (Platform.isAndroid) {
        downloadsDir = Directory('/storage/emulated/0/Download');
      } else {
        downloadsDir = await getApplicationDocumentsDirectory();
      }

      if (!await downloadsDir.exists()) {
        await downloadsDir.create(recursive: true);
      }

      final fileName =
          "sales_export_${DateTime.now().millisecondsSinceEpoch}.csv";
      final file = File(p.join(downloadsDir.path, fileName));

      await file.writeAsString(csvData);

      if (!await file.exists()) {
        throw Exception("CSV file was not created");
      }

      // SHOW COMPLETION DIALOG POPUP
      if (!mounted) return;

      showDialog(
        context: context,
        builder: (_) {
          return Dialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_circle_rounded,
                      color: Colors.green,
                      size: 50,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    "export_complete".tr(),
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "sales_export_success".tr(),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: Colors.grey),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.folder_rounded, color: Color(0xFF3f2e26)),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            "saved_downloads_folder".tr(),
                            style:
                                TextStyle(fontSize: 13, color: Colors.black87),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            side: const BorderSide(color: Color(0xFF3f2e26)),
                            foregroundColor: const Color(0xFF3f2e26),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () async {
                            Navigator.pop(context);
                            await OpenFilex.open(file.path);
                          },
                          icon: const Icon(Icons.folder_open),
                          label: Text("open".tr()),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF3f2e26),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () async {
                            await Share.shareXFiles(
                              [XFile(file.path)],
                              text: "sales_export_data".tr(),
                            );
                          },
                          icon: const Icon(Icons.share_rounded),
                          label: Text("share".tr()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      "done".tr(),
                      style: TextStyle(
                          color: Color(0xFF3f2e26),
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    } catch (e) {
      debugPrint("CSV export error: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "failed_export_csv".tr(args: [e.toString()]),
          ),
        ),
      );
    }
  }
}
