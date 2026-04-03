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
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            children: [
              // 1. Sales Graph
              SalesGraphWidget(salesList: _filteredSales, maxY: 5000),
              const SizedBox(height: 20),

              // REPLACED: Simple & Modern Filter Bar
              // --- Modern Filter Bar with Arrow and Reset ---
              Row(
                children: [
                  // Calendar Selector
                  Expanded(
                    child: GestureDetector(
                      onTap:
                          _showCustomDateRangePicker, // Your function to show showDateRangePicker
                      child: Container(
                        height: 45,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: const Color(0xFF3f2e26).withOpacity(0.1)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.03),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.date_range_rounded,
                                size: 20, color: Color(0xFF3f2e26)),
                            const SizedBox(width: 10),
                            Text(
                              _selectedRange == null
                                  ? "filter_by_date".tr()
                                  : "${DateFormat('MMM dd').format(_selectedRange!.start)} - ${DateFormat('MMM dd').format(_selectedRange!.end)}",
                              style: const TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF3f2e26),
                                  fontWeight: FontWeight.w500),
                            ),
                            const Spacer(),
                            const Icon(Icons.arrow_drop_down,
                                color: Colors.grey),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Reset Button (The Tan colored box)
                  GestureDetector(
                    onTap: _resetFilter,
                    child: Container(
                      alignment: Alignment.center,
                      width: 70,
                      height: 45,
                      decoration: BoxDecoration(
                          color: const Color(0xFFDAAB80),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFDAAB80).withOpacity(0.3),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ]),
                      child: Text("reset".tr(),
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 15),

              // NEW: Total Sales Display Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 15),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Column(
                  children: [
                    Text("total_sales_label".tr().toUpperCase(),
                        style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 10,
                            letterSpacing: 1.4,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 5),
                    Text("₱${totalSales.toStringAsFixed(2)}",
                        style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF3f2e26))),
                  ],
                ),
              ),

              const SizedBox(height: 10),

              // 3. Sales List
              if (groupedSales.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 50),
                  child: Text("no_sales_data".tr(),
                      style: const TextStyle(color: Colors.grey)),
                )
              else
                Column(
                  children: groupedSales.entries.map((entry) {
                    final monthYear = entry.key;
                    final sales = entry.value;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          child: Text(
                            monthYear,
                            style: const TextStyle(
                              fontSize: 14,
                              color: Colors.black54,
                            ),
                          ),
                        ),

                        // List Items
                        Column(
  children: sales.map((sale) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: Slidable(
        key: ValueKey(sale['date']),
        endActionPane: ActionPane(
          motion: const DrawerMotion(),
          extentRatio: 0.4,
          children: [
            // --- EDIT BUTTON ---
            SlidableAction(
              // --- EDIT BUTTON ---
                                      onPressed: (context) async {
                                        final result = await showDialog<
                                            Map<String, String>>(
                                          context: context,
                                          barrierDismissible: true,
                                          builder: (context) => AddSalesDialog(
                                              existingSale: sale),
                                        );

                                        if (result != null) {
                                          final masterList =
                                              SalesStorage().salesList;

                                          // Find the item in the Singleton list
                                          final index = masterList.indexWhere(
                                              (element) =>
                                                  element['date'] ==
                                                      sale['date'] &&
                                                  element['time'] ==
                                                      sale['time']);

                                          if (index != -1) {
                                            setState(() {
                                              // Update the ONLY list that matters
                                              masterList[index] = result;

                                              // Re-run the filter so _filteredSales gets the new data
                                              // and the Graph recalculates automatically
                                              _applyFilter();
                                            });
                                            await SalesStorage().saveSales();
                                          }
                                        }
                                      },
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
              icon: Icons.edit,
            ),
            // --- DELETE BUTTON ---
            SlidableAction(
              // --- DELETE BUTTON ---
                                      onPressed: (context) async {
                                        final confirm =
                                            await _showDeleteDialog(context);
                                        if (confirm) {
                                          setState(() {
                                            // 1. Remove from the Source of Truth (Singleton)
                                            SalesStorage()
                                                .salesList
                                                .removeWhere((element) =>
                                                    element['date'] ==
                                                        sale['date'] &&
                                                    element['time'] ==
                                                        sale['time']);

                                            // 2. Refresh everything
                                            _applyFilter();
                                          });
                                          // 3. Save to disk
                                          await SalesStorage().saveSales();
                                        }
                                      },
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              icon: Icons.delete,
            ),
          ],
        ),
        // --- THE VISUAL CARD ---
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
              // Timestamp: Original style and position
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
                      color: Color(0xFFF4EDE6),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.payments_outlined,
                        color: Color(0xFF573826), size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      "${sale['kilo']} kg",
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF3f2e26),
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text(
                        "PHP",
                        style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey),
                      ),
                      Text(
                        sale['price']!,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF573826),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }).toList(),
),
                        const SizedBox(height: 5),
                      ],
                    );
                  }).toList(),
                )
            ],
          ),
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
