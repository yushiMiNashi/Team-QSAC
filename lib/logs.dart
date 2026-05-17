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
import 'package:intl/intl.dart';
import 'dart:math' as math;

import 'dart:io';
import 'package:path_provider/path_provider.dart';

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

  DateTime? _startDate;
  DateTime? _endDate;

  String? _selectedQuality; // Can be null, 'Good', or 'Bad'

  bool _isInitialLoad = true;

  double get _totalSales {
    return _filteredSessions.fold(0.0, (sum, session) {
      // Using the getter defined in your SortingSession class
      return sum + session.estimatedTotalValue;
    });
  }

  // ---------------------------------------------------------
  // 2. LIFECYCLE METHODS
  // ---------------------------------------------------------

  @override
  void initState() {
    super.initState();
    _sortingService.addListener(_onDataChanged); 
    _loadCachedDataAndInit(); 

    if (_sortingService.sessions.isNotEmpty) {
      _isInitialLoad = false;
    }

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
    
      final filtered = _sortingService.sessions.where((session) {
        // 1. Hide timed out or synced sessions
        if (session.status == 'timed_out' || session.status == 'synced')
          return false;

        final sessionDate = session.timestamp;

        // 2. If a Date Range is active, use ONLY the range logic
       if (_startDate != null && _endDate != null) {
          return (sessionDate.isAfter(_startDate!) ||
                  sessionDate.isAtSameMomentAs(_startDate!)) &&
              (sessionDate.isBefore(_endDate!) ||
                  sessionDate.isAtSameMomentAs(_endDate!));
        }

        // 3. Fallback: If no range is selected, show everything (or use dropdowns if you still have them)
        final monthName = getMonthName(sessionDate.month);
        bool matchesYear = _selectedYear == null ||
            _selectedYear == sessionDate.year.toString();
        bool matchesMonth =
            _selectedMonth == null || _selectedMonth == monthName;

        final matchesQuality = switch (_selectedQuality) {
          "High Grade" => session.currentGoodWeight > 0,
          "Low Grade" => session.currentLowWeight > 0,
          _ => true,
        };

        return matchesYear && matchesMonth && matchesQuality;
      }).toList();

      filtered.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    setState(() {
      _filteredSessions = filtered;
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
    final pageContext = context;

    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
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
              onPressed: () => Navigator.of(dialogContext).pop(), // ✅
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
                Navigator.of(dialogContext).pop(); // ✅ dialog context
                await _sortingService.deleteSession(session.id);

                if (mounted) {
                  ScaffoldMessenger.of(pageContext).showSnackBar(
                    // ✅ page context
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
    bool isAnyFilterActive = _selectedYear != null ||
        _selectedMonth != null ||
        (_startDate != null && _endDate != null) ||
        _selectedQuality != null;

    // 2. Decide the data: Show all if filtering, otherwise take only 10
    final displayedSessions = isAnyFilterActive
        ? _filteredSessions
        : _filteredSessions.take(10).toList();

    // 3. Group the sessions we decided on
    final groupedEntries =
        _groupSessionsByMonth(displayedSessions).entries.toList();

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
        // padding: const EdgeInsets.all(15),
        padding: EdgeInsets.zero, 
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: groupedEntries.length + 2,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding:
                  const EdgeInsets.all(15), // Re-apply the 15px padding here
              child: Column(
                children: [
                  if (_sortingService.sessions.any((s) => s.status == 'synced'))
                    _buildSyncBanner(),
                  SortingGraphWidget(sessions: _filteredSessions),
                  const SizedBox(height: 0),
                ],
              ),
            );
          }

          if (index == 1) {
            return Column(
              children: [
                // Apply padding ONLY to the filter row
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  child: _buildFiltersRow(),
                ),

                const SizedBox(height: 15),

                // DO NOT wrap this in padding. It will now be full-bleed!
                // Inside if (index == 1)
                _buildRecordCountRow(displayedSessions.length),

                const SizedBox(height: 5),
              ],
            );
          }

          final entry = groupedEntries[index - 2];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                    vertical: 5.0,
                    horizontal: 20.0), // <-- CHANGE THIS horizontal: 5.0
                child: Text(
                  entry.key,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Colors.black54,
                    // fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              ...entry.value.map((session) {
                if (_selectedQuality == "High Grade") {
                  return SessionCard(
                    key: ValueKey(session.id),
                    session: session,
                    highlight: "good",
                    onDelete: () => _showDeleteDialog(session),
                  );
                }

                if (_selectedQuality == "Low Grade") {
                  return SessionCard(
                    key: ValueKey(session.id),
                    session: session,
                    highlight: "low",
                    onDelete: () => _showDeleteDialog(session),
                  );
                }

                return SessionCard(
                  key: ValueKey(session.id),
                  session: session,
                  onDelete: () => _showDeleteDialog(session),
                );
              }),
            ],
          );
        },
      ),
      bottomNavigationBar: _buildBottomNav(), // This is now defined below!
    );
  }

  // --- NEW: Defined Helper Methods to fix your errors ---
 Widget _buildFiltersRow() {
  bool isFiltered = _selectedYear != null ||
        _selectedMonth != null ||
        (_startDate != null && _endDate != null);
  bool isQualityFiltered = _selectedQuality != null;
  String filterLabel = "Filter";
    if (_selectedYear != null) filterLabel = "Year: $_selectedYear";
    if (_selectedMonth != null) filterLabel = _selectedMonth!;
    if (_startDate != null && _endDate != null) filterLabel = "Custom Range";
    return Column(
      children: [
        // --- TOP BUTTONS SECTION ---
        Row(
          children: [
            // 1. Filter Button (Separate Container)
            Expanded(
              child: Container(
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: InkWell(
                  onTap: () => _showFilterOptions(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color:
                          isFiltered ? const Color(0xFF3f2e26) : Colors.white,
                      borderRadius: BorderRadius.circular(
                          10), // Matches your white container
                      border: Border.all(
                          color: const Color(0xFF3f2e26).withOpacity(0.1)),
                    ),
                    child: Row(
                      // --- THE KEY LOGIC ---
                      // When NOT filtered: Center the content
                      // When filtered: Push items to the edges
                      mainAxisAlignment: isFiltered
                          ? MainAxisAlignment.spaceBetween
                          : MainAxisAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.tune_rounded,
                              size: 18,
                              color: isFiltered
                                  ? Colors.white
                                  : const Color(0xFF3f2e26),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              filterLabel,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: isFiltered
                                    ? Colors.white
                                    : const Color(0xFF3f2e26),
                              ),
                            ),
                          ],
                        ),

                        // The 'x' icon only appears and takes up space when filtered
                        if (isFiltered)
                          GestureDetector(
                            onTap: () {
                              setState(() {
                                _selectedYear = null;
                                _selectedMonth = null;
                                _startDate = null;
                                _endDate = null;
                              });
                              _applyFilter();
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
              ),
            ),

            // 2. The Vertical Bar (Floating in the middle)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Container(
                width: 1.3,
                height: 25, // Height of the floating vertical line
                color: Colors.grey.withOpacity(0.3),
              ),
            ),

            // 3. Quality Button (Separate Container)
            Expanded(
              child: Container(
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: InkWell(
                  onTap: () => _showQualityOptions(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: isQualityFiltered
                          ? const Color(0xFF3f2e26)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: const Color(0xFF3f2e26).withOpacity(0.1)),
                    ),
                    child: Row(
                      mainAxisAlignment: isQualityFiltered
                          ? MainAxisAlignment.spaceBetween
                          : MainAxisAlignment.center,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.grain_rounded, // Aesthetic quality icon
                              size: 18,
                              color: isQualityFiltered
                                  ? Colors.white
                                  : const Color(0xFF3f2e26),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              isQualityFiltered ? _selectedQuality! : "Quality",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: isQualityFiltered
                                    ? Colors.white
                                    : const Color(0xFF3f2e26),
                              ),
                            ),
                          ],
                        ),
                        if (isQualityFiltered)
                          GestureDetector(
                            onTap: () {
                              setState(() => _selectedQuality = null);
                              _applyFilter();
                            },
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.2),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.close_rounded,
                                  size: 14, color: Colors.white),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 15),

        // 4. The Horizontal Bar (Underneath the buttons)
        Divider(
          color: Colors.grey.withOpacity(0.2),
          thickness: 1.3,
          height: 1,
        ),

        // const SizedBox(height: 15), // Gap before the Date Picker UI

        // --- EXISTING: DATE PICKER & RESET ROW ---
        // Row(
        //   children: [
        //     Expanded(
        //       child: GestureDetector(
        //         onTap: () async {
        //           final picked = await CustomDateRangePicker.show(
        //             context: context,
        //             initialRange: (_startDate != null && _endDate != null)
        //                 ? DateTimeRange(start: _startDate!, end: _endDate!)
        //                 : null,
        //           );
        //           if (picked != null) {
        //             setState(() {
        //               _startDate = picked.start;
        //               _endDate = DateTime(picked.end.year, picked.end.month,
        //                   picked.end.day, 23, 59);
        //             });
        //             _applyFilter();
        //           }
        //         },
        //         child: Container(
        //           height: 45,
        //           padding: const EdgeInsets.symmetric(horizontal: 12),
        //           decoration: BoxDecoration(
        //             color: Colors.white,
        //             borderRadius: BorderRadius.circular(12),
        //             border: Border.all(
        //                 color: const Color(0xFF3f2e26).withOpacity(0.1)),
        //           ),
        //           child: Row(
        //             children: [
        //               const Icon(Icons.date_range_rounded,
        //                   size: 20, color: Color(0xFF3f2e26)),
        //               const SizedBox(width: 10),
        //               Text(
        //                 _startDate == null
        //                     ? "filter_by_date".tr()
        //                     : "${DateFormat('MMM dd').format(_startDate!)} - ${DateFormat('MMM dd').format(_endDate!)}",
        //                 style: const TextStyle(
        //                     fontSize: 13,
        //                     color: Color(0xFF3f2e26),
        //                     fontWeight: FontWeight.w500),
        //               ),
        //               const Spacer(),
        //               const Icon(Icons.arrow_drop_down, color: Colors.grey),
        //             ],
        //           ),
        //         ),
        //       ),
        //     ),
        //     const SizedBox(width: 10),
        //     GestureDetector(
        //       onTap: _resetFilter,
        //       child: Container(
        //         alignment: Alignment.center,
        //         width: 70,
        //         height: 45,
        //         decoration: BoxDecoration(
        //             color: const Color(0xFFDAAB80),
        //             borderRadius: BorderRadius.circular(12)),
        //         child: Text("reset".tr(),
        //             style: const TextStyle(
        //                 color: Colors.white, fontWeight: FontWeight.bold)),
        //       ),
        //     ),
        //   ],
        // ),

        // const SizedBox(height: 16),

        // --- TOTAL SALES CARD ---
        // Container(
        //   width: double.infinity,
        //   padding: const EdgeInsets.symmetric(vertical: 16),
        //   decoration: BoxDecoration(
        //     color: Colors.white,
        //     borderRadius: BorderRadius.circular(12),
        //     boxShadow: [
        //       BoxShadow(
        //         color: Colors.black.withOpacity(0.03),
        //         blurRadius: 10,
        //         offset: const Offset(0, 4),
        //       ),
        //     ],
        //   ),
        //   child: Column(
        //     children: [
        //       Text(
        //         "total_sales_label".tr().toUpperCase(),
        //         style: const TextStyle(
        //           color: Colors.grey,
        //           fontSize: 10,
        //           letterSpacing: 1.2,
        //           fontWeight: FontWeight.bold,
        //         ),
        //       ),
        //       const SizedBox(height: 4),
        //       Text(
        //         "₱${_totalSales.toStringAsFixed(2)}",
        //         style: const TextStyle(
        //           fontSize: 28,
        //           fontWeight: FontWeight.bold,
        //           color: Color(0xFF3f2e26),
        //         ),
        //       ),
        //     ],
        //   ),
        // ),
      ],
    );
  }

 Widget _buildRecordCountRow(int count) {
    return Container(
      width: double.infinity, // Fill the device width
      color: Colors.white, // Solid white background
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            "$count records",
            style:  TextStyle(
              color: Colors.grey.shade600,
              fontSize: 14,
            ),
          ),
          GestureDetector(
            // onTap: _exportLogsToCSV,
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

  Future<void> _loadCachedDataAndInit() async {
    if (_sortingService.sessions.isEmpty) {
      await _sortingService.init();
    }
    if (_sortingService.sessions.isNotEmpty) {
      if (mounted) {
        setState(() => _isInitialLoad = false); // ✅ No nested setState
        _applyFilter(); // ✅ Called separately
      }
    }
    // _sortingService.addListener(_onDataChanged);
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && _isInitialLoad) {
        setState(() => _isInitialLoad = false);
      }
    });
  }

  void _showFilterOptions(BuildContext context) {
    final PageController _pageController = PageController();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(builder: (BuildContext context, StateSetter setModalState) {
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
                  _buildCustomPickerPage(_pageController, setModalState), // Add this new page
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

  // --- Main Menu Page ---
  Widget _buildMainMenu(PageController controller) {
  return Column(
    mainAxisSize: MainAxisSize.min, // Content-hugging
    children: [
      const SizedBox(height: 12),
      _buildHandleBar(),
      // Reduced vertical padding here
      const Padding(
        padding: EdgeInsets.symmetric(vertical: 15), 
        child: Text(
          "Filter by", 
          style: TextStyle(
            fontSize: 18, 
            fontWeight: FontWeight.bold, 
            color: Color(0xFF3f2e26)
          )
        ),
      ),
      
      _buildFilterListCard(
        icon: Icons.calendar_today_rounded,
        title: "Year",
        subtitle: "Filter logs by a specific year",
        onTap: () => controller.animateToPage(1, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut),
      ),
      
      const SizedBox(height: 8), // Smaller gaps between cards
      
      _buildFilterListCard(
        icon: Icons.calendar_month_rounded,
        title: "Month",
        subtitle: "View logs for a particular month",
        onTap: () => controller.animateToPage(2, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut),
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

// --- Helper for the Header with Back Button ---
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

  Widget _buildHandleBar() {
    return Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
            color: Colors.grey[300], borderRadius: BorderRadius.circular(10)));
  }

  Widget _buildCustomPickerPage(
      PageController controller, StateSetter setModalState) {
    // Check if both dates are selected to enable the button
    bool canApply = _startDate != null && _endDate != null;

    return Column(
      children: [
        _buildSubPageHeader("Custom Range", controller),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              const SizedBox(height: 10),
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
                    // REFRESH THE POPUP UI
                    setModalState(() {});
                  }
                },
              ),
              const SizedBox(height: 15),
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
                    // REFRESH THE POPUP UI
                    setModalState(() {});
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
                          _applyFilter(); // Triggers your logic to filter the list
                          Navigator.pop(context); // Closes the modal
                        }
                      : null, // Button is disabled if dates are null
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
                title: "High Grade",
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

  // Future<void> _exportLogsToCSV() async {
  //   try {
  //     // 1. Build CSV content
  //     String csv = "Date,Quality,Status,Value\n";

  //     for (final s in _filteredSessions) {
  //       final date = DateFormat('yyyy-MM-dd HH:mm').format(s.timestamp);
  //       csv += "$date,${s.quality},${s.status},${s.estimatedTotalValue}\n";
  //     }

  //     // 3. Get Downloads folder
  //     final dir = Directory('/storage/emulated/0/Download');

  //     if (!await dir.exists()) {
  //       throw Exception("Downloads folder not found");
  //     }

  //     // 4. Create file
  //     final fileName =
  //         "logs_export_${DateTime.now().millisecondsSinceEpoch}.csv";

  //     final file = File("${dir.path}/$fileName");

  //     await file.writeAsString(csv);

  //     if (!mounted) return;

  //     // 5. Success UI (simple but clean)
  //     ScaffoldMessenger.of(context).showSnackBar(
  //       SnackBar(
  //         content: const Text("Logs exported successfully"),
  //         action: SnackBarAction(
  //           label: "Open",
  //           onPressed: () {
  //             // optional later: open file
  //           },
  //         ),
  //       ),
  //     );
  //   } catch (e) {
  //     if (!mounted) return;

  //     ScaffoldMessenger.of(context).showSnackBar(
  //       SnackBar(content: Text("Export failed: $e")),
  //     );
  //   }
  // }

  List<dynamic> get _expandedSessions {
    if (_selectedQuality == null) {
      return _filteredSessions;
    }

    final List<dynamic> expanded = [];

    for (var session in _filteredSessions) {
      if (_selectedQuality == "High Grade") {
        if (session.currentGoodWeight > 0) {
          expanded.add(_GoodOnlyView(session));
        }
      } else if (_selectedQuality == "Low Grade") {
        if (session.currentLowWeight > 0) {
          expanded.add(_LowOnlyView(session));
        }
      }
    }

    return expanded;
  }

  
}

class _GoodOnlyView {
  final SortingSession session;
  _GoodOnlyView(this.session);
}

class _LowOnlyView {
  final SortingSession session;
  _LowOnlyView(this.session);
}


