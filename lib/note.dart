import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:easy_localization/easy_localization.dart';

// --- App Screens ---
import 'home.dart';
import 'logs.dart';
import 'settings.dart';
import 'addSales.dart';
import 'salesGraph.dart';
import 'datePicker.dart';
import 'bean_metrics_widgets.dart'; // Add this line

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
  // --- State Variables ---
  int _selectedIndex = 2;
  final List<Map<String, String>> _salesList = SalesStorage().salesList;
  List<Map<String, String>> _filteredSales = [];

  DateTime? _startDate;
  DateTime? _endDate;
  DateTimeRange? _selectedRange;

  // Filters
  String? _selectedMonth;
  String? _selectedYear;
  List<String> years = [];

  // --- Helpers ---
  List<String> get months => List.generate(
      12, (i) => tr('months.${i + 1}')); // Fetch current localized months

  // --- Lifecycle ---
  @override
  void initState() {
    super.initState();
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
        _salesList.insert(0, result);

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

      await SalesStorage().saveSales();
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
      if (_selectedRange == null) {
        _filteredSales = List.from(_salesList);
      } else {
        _filteredSales = _salesList.where((sale) {
          final date = DateTime.tryParse(sale['date'] ?? "");
          if (date == null) return false;

          // Normalized dates to ignore time for precise range comparison
          final start = DateTime(_selectedRange!.start.year,
              _selectedRange!.start.month, _selectedRange!.start.day);
          final end = DateTime(_selectedRange!.end.year,
              _selectedRange!.end.month, _selectedRange!.end.day);
          final current = DateTime(date.year, date.month, date.day);

          return current.isAtSameMomentAs(start) ||
              current.isAtSameMomentAs(end) ||
              (current.isAfter(start) && current.isBefore(end));
        }).toList();
      }
    });
  }

  Future<void> _showMyDateRangePicker() async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(hours: 23)),
      initialDateRange: _selectedRange,
      saveText: "save".tr(),
      helpText: "select_range".tr(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            // Use DialogThemeData to fix your earlier error
            dialogTheme: DialogThemeData(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
            ),
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF3f2e26), // Dark Cacao
              onPrimary: Colors.white,
              onSurface: Color(0xFF3f2e26),
              secondary: Color(0xFFDAAB80), // Tan selection bridge
            ),
          ),
          child: Localizations.override(
            context: context,
            locale: context.locale, // Forces language sync
            child: child!,
          ),
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedRange = picked;
        _applyFilter();
      });
    }
  }

  void _resetFilter() {
    setState(() {
      _selectedRange = null;
      _filteredSales = List.from(_salesList);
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

  Future<void> _showCustomDateRangePicker() async {
    // CALLING THE EXTERNAL CLASS FROM datePicker.dart
    final DateTimeRange? picked = await CustomDateRangePicker.show(
      context: context,
      initialRange: _selectedRange,
    );

    if (picked != null) {
      setState(() {
        _selectedRange = picked;
        _startDate = picked.start;
        _endDate = DateTime(
            picked.end.year, picked.end.month, picked.end.day, 23, 59, 59);
      });
      _applyFilter();
    }
  }

  // --- UI Build ---
  @override
  Widget build(BuildContext context) {
    final groupedSales = _groupSalesByMonthYear(context, _filteredSales);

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
            // --- Section 1: Graph & Metrics (Needs Padding) ---
            Padding(
              padding: const EdgeInsets.all(15.0),
              child: Column(
                children: [
                  SalesGraphWidget(salesList: _filteredSales, maxY: 5000),
                  const SizedBox(height: 20),
                  const BeanMetricsSection(
                    // Use your existing variables here
                    goodWeight: "5.32",
                    badWeight: "2.14",
                    goodHistoryValue: "- 2kg",
                    goodHistoryDesc: " sold yesterday",
                    badHistoryValue: "+ 500g",
                    badHistoryDesc: " added last week",
                  ),
                  const SizedBox(height: 20),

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
                        fontSize: 18, fontWeight: FontWeight.w500),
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
                            fontSize: 32, fontWeight: FontWeight.w400),
                      ),
                      const SizedBox(width: 8),
                      const Text("PHP",
                          style: TextStyle(
                              fontSize: 14, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ],
              ),
            ),

            // --- Section 3: Sales List (Needs Padding) ---
            Padding(
              padding: const EdgeInsets.all(15.0),
              child: groupedSales.isEmpty
                  ? const Text("No sales data")
                  : Column(
                      children: groupedSales.entries.map((entry) {
                        final monthYear = entry.key;
                        final sales = entry.value;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(monthYear,
                                style: const TextStyle(color: Colors.black54)),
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
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: Slidable(
        key: ValueKey(sale['date']! + (sale['time'] ?? "")),
        endActionPane: ActionPane(
          motion: const DrawerMotion(),
          extentRatio: 0.4,
          children: [
            SlidableAction(
              onPressed: (context) =>
                  _openEditDialog(sale), // Uses helper above
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
              icon: Icons.edit,
            ),
            SlidableAction(
              onPressed: (context) => _handleDelete(sale), // Uses helper above
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              icon: Icons.delete,
            ),
          ],
        ),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "${DateFormat('MM/dd/yyyy').format(DateTime.parse(sale['date']!))} • ${sale['time']}",
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: const BoxDecoration(
                        color: Color(0xFFF4EDE6), shape: BoxShape.circle),
                    child: const Icon(Icons.payments_outlined,
                        color: Color(0xFF573826), size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text("${sale['kilo']} kg",
                        style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF3f2e26))),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text("PHP",
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey)),
                      Text(sale['price']!,
                          style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF573826))),
                    ],
                  ),
                ],
              ),
            ],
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
      builder: (context) => AddSalesDialog(existingSale: sale), // [cite: 106]
    );

    if (result != null) {
      final masterList = SalesStorage().salesList; // [cite: 108]
      final index = masterList.indexWhere((element) =>
          element['date'] == sale['date'] &&
          element['time'] == sale['time']); // [cite: 110, 112]

      if (index != -1) {
        setState(() {
          masterList[index] = result; // [cite: 114]
          _applyFilter(); // [cite: 116]
        });
        await SalesStorage().saveSales(); // [cite: 117]
      }
    }
  }

// --- Helper: Handle Delete ---
  Future<void> _handleDelete(Map<String, String> sale) async {
    final confirm = await _showDeleteDialog(context); // [cite: 121]
    if (confirm) {
      setState(() {
        SalesStorage().salesList.removeWhere((element) =>
            element['date'] == sale['date'] &&
            element['time'] == sale['time']); // [cite: 123, 126]
        _applyFilter(); // [cite: 127]
      });
      await SalesStorage().saveSales(); // [cite: 128]
    }
  }

  // Helper Widget for Dropdown Containers
  Widget _buildDropdownContainer({required Widget child}) {
    return Container(
      width: 110,
      height: 35,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFDBDBDB),
        borderRadius: BorderRadius.circular(50),
        border: Border.all(color: const Color.fromARGB(255, 148, 148, 148)),
      ),
      child: child,
    );
  }
}
