import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:easy_localization/easy_localization.dart';
// import 'package:supabase_flutter/supabase_flutter.dart';
import 'Notification_service.dart';

// --- App Screens & Widgets ---
import 'home.dart';
import 'sales.dart';
import 'settings.dart';
import 'sorting_graph.dart';
import 'session_card.dart';

// --- Services ---
import 'sorting_service.dart';

class LogsPage extends StatefulWidget {
  const LogsPage({super.key});

  @override
  State<LogsPage> createState() => _LogsPageState();
}

class _LogsPageState extends State<LogsPage> {
  // ---------------------------------------------------------
  // 1. STATE VARIABLES
  // ---------------------------------------------------------
  int _selectedIndex = 1; // Current Tab Index (Logs)

  // The "Live Wire" to your database
  final SortingService _sortingService = SortingService.instance;

  // Filtering State
  String? _selectedMonth;
  String? _selectedYear;
  List<SortingSession> _filteredSessions = [];

  bool _isInitialLoad = true;

  // ---------------------------------------------------------
  // 2. LIFECYCLE METHODS
  // ---------------------------------------------------------

  @override
  void initState() {
    super.initState();

    _loadCachedDataAndInit();

    // 1. Initialize service
    _sortingService.init();

    // 2. Check if we actually need to show the loading spinner.
    // If the service already has data, we don't need to show "Initial Load".
    if (_sortingService.sessions.isNotEmpty) {
      _isInitialLoad = false;
    }

    _sortingService.addListener(_onDataChanged);
    _applyFilter();
  }

  void _onDataChanged() {
    if (mounted) {
      setState(() {
        // Data has arrived or updated, so we definitely aren't in initial load anymore
        _isInitialLoad = false;

        if (_selectedYear != null && !_availableYears.contains(_selectedYear)) {
          _selectedYear = null;
        }
      });
      _applyFilter();
    }
  }

  @override
  void dispose() {
    _sortingService.removeListener(_onDataChanged);
    super.dispose();
  }

  // ---------------------------------------------------------
  // 3. FILTERING LOGIC
  // ---------------------------------------------------------

  String getMonthName(int month) {
    return tr(
        'months.$month'); // Ensure 'months.1', 'months.2' etc. exist in JSON
  }

  List<String> get _monthNames => List.generate(12, (i) => getMonthName(i + 1));

  List<String> get _availableYears {
    if (_sortingService.sessions.isEmpty)
      return [DateTime.now().year.toString()];
    final years = _sortingService.sessions
        .map((s) => s.timestamp.year.toString())
        .toSet()
        .toList();
    years.sort((a, b) => b.compareTo(a)); // Sort Descending (Newest first)
    return years;
  }

  /// groups sessions by "Month Year" string for the list view
  Map<String, List<SortingSession>> _groupSessionsByMonth(
      List<SortingSession> sessions) {
    final Map<String, List<SortingSession>> grouped = {};

    for (var session in sessions) {
      final date = session.timestamp;
      final String monthKey = "${getMonthName(date.month)} ${date.year}";

      grouped.putIfAbsent(monthKey, () => []);
      grouped[monthKey]!.add(session);
    }
    return grouped;
  }

  /// Filters the main list based on selected dropdowns
  void _applyFilter() {
    setState(() {
      // We reach into the service to get the FRESH sessions list
      _filteredSessions = _sortingService.sessions.where((session) {
        // 1. If it's the Ghost Row, hide it completely
        if (session.status == 'timed_out') return false;

        // 2. If it's currently "synced", show the banner but hide the card for now
        if (session.status == 'synced') return false;

        final date = session.timestamp;
        final monthName = getMonthName(date.month);

        final monthMatch =
            _selectedMonth == null || _selectedMonth == monthName;
        final yearMatch =
            _selectedYear == null || _selectedYear == date.year.toString();

        return monthMatch && yearMatch;
      }).toList();

      // Keep the newest ones at the top
      _filteredSessions.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    });
  }

  /// Resets filters to show all data
  void _resetFilter() {
    setState(() {
      _selectedMonth = null;
      _selectedYear = null;
      // This will pull the fresh list from the service and sort it
      _applyFilter();
    });
  }

  // ---------------------------------------------------------
  // 4. ACTIONS (START SORT / DELETE)
  // ---------------------------------------------------------

  // void _startNewSort() {
  //   // Now calling the new Supabase-connected method
  //   _sortingService.startNewSortingSession();
  // }

  void _showDeleteDialog(SortingSession session) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          icon: const Icon(Icons.delete_forever_outlined,
              color: Colors.red, size: 40),
          title: Text(
            "delete_confirm_msg".tr(),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              ),
              child: Text("cancel".tr(),
                  style: const TextStyle(color: Colors.black87)),
              onPressed: () => Navigator.of(context).pop(),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFc82729),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              ),
              child: Text("delete".tr()),
              onPressed: () async {
                // 1. Close the dialog immediately
                Navigator.of(context).pop();

                // 2. AWAIT the actual deletion
                // We only pass session.id now because Cascade Delete handles the images!
                await _sortingService.deleteSession(session.id);

                // Optional: Show a small snackbar to confirm it worked
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Batch deleted successfully")),
                  );
                }
              },
            ),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------
  // 5. NAVIGATION
  // ---------------------------------------------------------

  void _onItemTapped(int index) async {
    if (index == 1) return; // Already on Logs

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
    } else if (index == 2) {
      await Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const SalesPage(),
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

    // Fallback state update
    if (mounted) {
      setState(() {
        _selectedIndex = index;
      });
    }
  }

  // ---------------------------------------------------------
  // 6. UI BUILD (Optimized & Fixed)
  // ---------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final groupedEntries =
        _groupSessionsByMonth(_filteredSessions).entries.toList();

    if (_isInitialLoad && _filteredSessions.isEmpty) {
      return Scaffold(
        backgroundColor: const Color(0xFFe9e7e8),
        appBar: AppBar(backgroundColor: const Color(0xFF3f2e26), elevation: 0),
        body: const Center(
          child: CircularProgressIndicator(color: Color(0xFF3f2e26)),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFe9e7e8),
      appBar: AppBar(
        backgroundColor: const Color(0xFF3f2e26),
        automaticallyImplyLeading: false,
        flexibleSpace: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                'logs_title'.tr(),
                style: const TextStyle(color: Colors.white, fontSize: 18),
              ),
            ],
          ),
        ),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(15),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: groupedEntries.length + 2,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              children: [
                if (_sortingService.sessions.any((s) => s.status == 'synced'))
                  _buildSyncBanner(),
                SortingGraphWidget(sessions: _filteredSessions),
                const SizedBox(height: 20),
              ],
            );
          }

          if (index == 1) {
            return Column(
              children: [
                _buildFiltersRow(), // This is now defined below!
                const SizedBox(height: 15),
                if (groupedEntries.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 50),
                    child: Text("No logs found",
                        style: TextStyle(color: Colors.grey)),
                  ),
              ],
            );
          }

          final entry = groupedEntries[index - 2];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 10.0, horizontal: 5.0),
                child: Text(
                  entry.key,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Colors.black54,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              ...entry.value.map((session) => SessionCard(
                    key: ValueKey(session.id),
                    session: session,
                    onDelete: () => _showDeleteDialog(session),
                  )),
            ],
          );
        },
      ),
      bottomNavigationBar: _buildBottomNav(), // This is now defined below!
    );
  }

  // --- NEW: Defined Helper Methods to fix your errors ---

  Widget _buildFiltersRow() {
    return SizedBox(
      height: 40,
      width: double.infinity,
      child: Row(
        children: [
          _buildDropdownContainer(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                hint: Text('month'.tr(),
                    style:
                        const TextStyle(fontSize: 12, color: Colors.black54)),
                value: _selectedMonth,
                isExpanded: true,
                items: _monthNames
                    .map((month) =>
                        DropdownMenuItem(value: month, child: Text(month)))
                    .toList(),
                onChanged: (value) {
                  _selectedMonth = value;
                  _applyFilter();
                },
              ),
            ),
          ),
          const SizedBox(width: 10),
          _buildDropdownContainer(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                hint: Text('year'.tr(),
                    style:
                        const TextStyle(fontSize: 12, color: Colors.black54)),
                value: _selectedYear,
                isExpanded: true,
                items: _availableYears
                    .map((year) =>
                        DropdownMenuItem(value: year, child: Text(year)))
                    .toList(),
                onChanged: (value) {
                  _selectedYear = value;
                  _applyFilter();
                },
              ),
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: _resetFilter,
            child: Container(
              alignment: Alignment.center,
              width: 80,
              height: 35,
              decoration: BoxDecoration(
                  color: const Color(0xFFDAAB80),
                  borderRadius: BorderRadius.circular(50)),
              child: Text("reset".tr(),
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w500)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNav() {
    return BottomNavigationBar(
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
        BottomNavigationBarItem(icon: Icon(Icons.attach_money), label: 'Sales'),
        BottomNavigationBarItem(icon: Icon(Icons.settings), label: 'Settings'),
      ],
      elevation: 5,
    );
  }

  Widget _buildSyncBanner() {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 500),
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
              offset: Offset(0, (1 - value) * -10), child: child),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 20),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [
            Colors.orange.shade50.withOpacity(0.9),
            Colors.white.withOpacity(0.9)
          ]),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.orange.shade200.withOpacity(0.5)),
        ),
        child: Row(
          children: [
            const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.orange)),
            const SizedBox(width: 15),
            Text("sync_banner".tr(),
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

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

  Future<void> _loadCachedDataAndInit() async {
    await _sortingService.init();
    if (_sortingService.sessions.isNotEmpty) {
      setState(() {
        _isInitialLoad = false;
        _applyFilter();
      });
    }
    _sortingService.addListener(_onDataChanged);
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && _isInitialLoad) {
        setState(() => _isInitialLoad = false);
      }
    });
  }
}
