import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:easy_localization/easy_localization.dart';
import 'dart:io';
import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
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
  
  bool get isAnyFilterActive => isDateFiltered || _selectedQuality != null;
  // --- State Variables ---
  int _selectedIndex = 2;
  final List<Map<String, String>> _salesList = SalesStorage().salesList;
  List<Map<String, String>> _filteredSales = [];

  DateTime? _startDate;
  DateTime? _endDate;

  String? _selectedQuality;
  String? _selectedMonth;
  String? _selectedYear;

  // Inside _AddSalesDialogState
  int selectedMonth = DateTime.now().month;
  int selectedDate = DateTime.now().day;
  int selectedYear = DateTime.now().year; // Rename or use this for selection

  final List<String> _availableYears = [
    "2026"
  ]; // Add yours here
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
          final start = DateTime(_startDate!.year, _startDate!.month, _startDate!.day);
          final end = DateTime(_endDate!.year, _endDate!.month, _endDate!.day, 23, 59, 59);
          
          if (saleDate.isBefore(start) || saleDate.isAfter(end)) {
            matchesDate = false;
          }
        } 
        // 2. Only check Month/Year if NO custom range is active
        else if (_selectedMonth != null || _selectedYear != null) {
          if (_selectedYear != null && saleDate.year.toString() != _selectedYear) {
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
                  SalesGraphWidget(salesList: _filteredSales, maxY: 5000),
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

                        // 2. Pass the dynamic live activity history values (+500g, -2kg, etc.)
                        // goodHistoryValue: inv.goodHistoryValue,
                        // badHistoryValue: inv.lowHistoryValue,

                        // 3. Pass the relative timeline description texts (added today, sold yesterday, etc.)
                        // goodHistoryDesc: inv.goodHistoryDesc,
                        // badHistoryDesc: inv.lowHistoryDesc,
                      );
                    },
                  ),
                  // const SizedBox(height: 20),

                  // Modern Filter Bar
                  // Row(
                  //   children: [
                  //     Expanded(
                  //       child: GestureDetector(
                  //         onTap: _showCustomDateRangePicker,
                  //         child: Container(
                  //             /* ... your existing filter UI code ... */),
                  //       ),
                  //     ),
                  //     const SizedBox(width: 10),
                  //     GestureDetector(
                  //       onTap: _resetFilter,
                  //       child: Container(
                  //           /* ... your existing reset button code ... */),
                  //     ),
                  //   ],
                  // ),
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
  child: Row(
    children: [
      // FILTER BUTTON
      Expanded(
        child: _buildFilterButton(
                      // Show Month name or Year if selected, otherwise "Filter"
                      label: _selectedMonth ?? _selectedYear ?? "Filter",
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
                      height: 25, // Height of the floating vertical line
                      color: Colors.grey.withOpacity(0.3),
                    ),
                  ),


      // QUALITY BUTTON
      Expanded(
        child: _buildFilterButton(
                      label: _selectedQuality ?? "Quality",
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
  padding: const EdgeInsets.symmetric(horizontal: 24.0),
  child: Text(
    monthYear, // Your variable for the "May 2026" text
    style: const TextStyle(
      fontSize: 14,
      // fontWeight: FontWeight.bold,
      color: Colors.black54, // Or whatever color style you are using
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
          BottomNavigationBarItem(icon: Icon(Icons.description), label: 'Logs'),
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

    if (lowQuality.contains('good') || lowQuality.contains('High Grade'.toLowerCase())) {
      badgeBgColor = const Color(0xFFD3A280);
      badgeTextColor = Colors.white;
    } else if (lowQuality.contains('bad') || lowQuality.contains('Low Grade'.toLowerCase())) {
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

  

  void _showFilterOptions(BuildContext context) {
    final PageController _pageController = PageController();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(builder:   (BuildContext context, StateSetter setModalState) {
          return Container(
            margin: const EdgeInsets.all(16),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: const Color(0xFFF8F8F8),
              borderRadius: BorderRadius.circular(30),
            ),
            // REDUCED HEIGHT: Change 0.5 to 0.4 for a more compact look
            height: MediaQuery.of(context).size.height * 0.42,
            child: Padding(
              // SIDE PADDING: Adds space between the list cards and the container edge
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _buildMainMenu(_pageController),
                  _buildYearSelectionPage(_pageController),
                  _buildMonthSelectionPage(_pageController),
                  _buildCustomPickerPage(
                      _pageController, setModalState), // Add this new page
                ],
              ),
            ),
          );
        });
        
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
                      : "Select Date",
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
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  "Filter by Quality",
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF3f2e26)),
                ),
              ),

              // GOOD OPTION - Green Circle
              _buildQualityListCard(
                color: const Color(0xFFD9A57E),
                title: "Low Grade",
                subtitle: "Show only high-quality logs",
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
                title: "Low Grade",
                subtitle: "Show only low-quality logs",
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

  Widget _buildMainMenu(PageController controller) {
    return Column(
      mainAxisSize: MainAxisSize.min, // Content-hugging
      children: [
        const SizedBox(height: 12),
        _buildHandleBar(),
        // Reduced vertical padding here
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 15),
          child: Text("Filter by",
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF3f2e26))),
        ),

        _buildFilterListCard(
          icon: Icons.calendar_today_rounded,
          title: "Year",
          subtitle: "Filter logs by a specific year",
          onTap: () => controller.animateToPage(1,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut),
        ),

        const SizedBox(height: 8), // Smaller gaps between cards

        _buildFilterListCard(
          icon: Icons.calendar_month_rounded,
          title: "Month",
          subtitle: "View logs for a particular month",
          onTap: () => controller.animateToPage(2,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut),
        ),

        const SizedBox(height: 8),

        // 3. Custom Range Card (The Missing Piece!)
        _buildFilterListCard(
          icon: Icons.date_range_rounded,
          title: "Custom Range",
          subtitle: "Select a start and end date",
          onTap: () => controller.animateToPage(3,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut),
        ),
      ],
    );
  }

// --- Year Selection Page ---
  Widget _buildYearSelectionPage(PageController controller) {
    return Column(
      children: [
        _buildSubPageHeader("Select Year", controller),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3, // 3 years per row
              childAspectRatio: 2.2, // Rectangular shape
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
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                                color: const Color(0xFF3f2e26).withOpacity(0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 4))
                          ]
                        : [],
                  ),
                  child: Text(
                    year,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color:
                          isSelected ? Colors.white : const Color(0xFF3f2e26),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

// --- Month Selection Page ---
  Widget _buildMonthSelectionPage(PageController controller) {
    return Column(
      children: [
        _buildSubPageHeader("Select Month", controller),
        Expanded(
          child: GridView.builder(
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
                    month.substring(0, 3), // Show "Jan", "Feb", etc.
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color:
                          isSelected ? Colors.white : const Color(0xFF3f2e26),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCustomPickerPage(
      PageController controller, StateSetter setModalState) {
    // Check if both dates are selected to enable the button
    bool canApply = _startDate != null && _endDate != null;

    return Column(
      children: [
        // 1. THIS ADDS YOUR HEADER (BACK ARROW & "CUSTOM RANGE" TEXT)
        _buildSubPageHeader("Custom Range", controller),

        // 2. THIS ADDS THE PADDING TO MATCH THE REST OF YOUR APP
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              const SizedBox(height: 10),

              // START DATE CARD
              _buildDateInputCard(
                label: "Start Date",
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
                    setModalState(() {}); // Refreshes the popup instantly
                  }
                },
              ),

              const SizedBox(height: 15),

              // END DATE CARD
              _buildDateInputCard(
                label: "End Date",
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
                    setModalState(() {}); // Refreshes the popup instantly
                  }
                },
              ),

              const SizedBox(height: 30),

              // THE APPLY BUTTON
              SizedBox(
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
                    "Apply Custom Range",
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
      ],
    );
  }


  Widget _buildSubPageHeader(String title, PageController controller) {
    return Padding(
      padding: const EdgeInsets.all(15),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
            onPressed: () => controller.animateToPage(0,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut),
          ),
          Expanded(
            child: Text(title,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 48), // Balancing spacer for the back button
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

  return Expanded(
    child: InkWell(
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
        child: Row(
          // CENTER when default, START when filtered
          mainAxisAlignment: isActive ? MainAxisAlignment.start : MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: isActive ? Colors.white : activeColor,
            ),
            const SizedBox(width: 8),
            
            // Text logic
            isActive 
              ? Expanded( // Expanded pushes the 'X' to the far right
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14, 
                      fontWeight: FontWeight.bold, 
                      color: Colors.white
                    ),
                  ),
                )
              : Text(
                  label,
                  style: TextStyle(
                    fontSize: 14, 
                    fontWeight: FontWeight.bold, 
                    color: activeColor
                  ),
                ),

            // Plain 'X' button (no background circle)
            if (isActive)
                GestureDetector(
                  onTap: () {
                    // Fixed: Removed "onClear:" syntax error
                    setState(() {
                      _selectedYear = null;
                      _selectedMonth = null;
                      _startDate = null;
                      _endDate = null;
                      _selectedQuality = null;
                    });
                    _applyFilter(); // Move this outside or inside setState
                    
                  },
                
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
          ],
        ),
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
            // Pluralize automatically: "1 record" vs "5 records"
            "$count ${count == 1 ? 'record' : 'records'}",
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 14,
              // fontWeight: FontWeight.w500,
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

  Future<void> _showExportDialog() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: const [
              Icon(Icons.upload_file_rounded, color: Color(0xFF3f2e26)),
              SizedBox(width: 10),
              Text("Export Data"),
            ],
          ),
          content: const Text(
            "Export your sales data as a CSV file and share it with other apps.",
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text("Cancel", style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF3f2e26),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.download, color: Colors.white),
              label: const Text("Export", style: TextStyle(color: Colors.white)),
              onPressed: () => Navigator.pop(context, true),
            ),
          ],
        );
      },
    );

    if (confirm == true) {
      _exportCsvFile();
    }
  }

  Future<void> _exportCsvFile() async {
    try {
      List<List<dynamic>> rows = [];

      // HEADER
      rows.add([
        "id",
        "date",
        "time",
        "kilo",
        "unit",
        "price",
        "quality",
      ]);

      // DATA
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

      // Downloads folder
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

      // SUCCESS DIALOG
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
                  // Success Icon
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

                  // Title
                  const Text(
                    "Export Complete",
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 10),

                  // Subtitle
                  Text(
                    "Sales data exported successfully.",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade600,
                    ),
                  ),

                  const SizedBox(height: 20),

                  // File Path Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.folder_rounded,
                          color: Color(0xFF3f2e26),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            "Saved in Downloads folder",
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Buttons Row
                  Row(
                    children: [
                      // Open Button
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () async {
                            Navigator.pop(context);
                            await OpenFilex.open(file.path);
                          },
                          icon: const Icon(Icons.folder_open),
                          label: const Text("Open"),
                        ),
                      ),

                      const SizedBox(width: 12),

                      // Share Button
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
                              text: "📊 Sales Export Data",
                            );
                          },
                          icon: const Icon(Icons.share_rounded),
                          label: const Text("Share"),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // Done Button
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text("Done"),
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
          content: Text("Failed to export CSV: $e"),
        ),
      );
    }
  }

  // Color _getQualityColor(String? quality) {
  //   switch (quality?.toLowerCase()) {
  //     case 'good':
  //     case 'premium':
  //       return const Color(0xFFD9A57E); // Clean Green
  //     case 'rejected':
  //     case 'bad':
  //       return const Color(0xFF3f2e26); // Soft Red
  //     default:
  //       return const Color(0xFFC9B7AB); // Default Warm Brown if empty
  //   }
  // }


}
