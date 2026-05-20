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


import 'dart:convert';
import 'dart:io';
import 'package:csv/csv.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:open_filex/open_filex.dart';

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


  void _showVoidDialog(SortingSession session) {
    final pageContext = context;

    // ✅ FIX: Strict calculation check.
    // A batch is ONLY partially used if the used amount is greater than zero
    // AND it hasn't completely consumed the whole batch yet.
    final bool isPartiallyUsed = (session.usedGoodWeight > 0 &&
            session.usedGoodWeight < session.currentGoodWeight) ||
        (session.usedLowWeight > 0 &&
            session.usedLowWeight < session.currentLowWeight);

    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          icon: const Icon(
            Icons.remove_circle_outline_rounded,
            color: Color(0xFF3f2e26),
            size: 40,
          ),
          title: Text(
            "cancel_batch_title".tr(),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                "cancel_batch_message".tr(args: [session.batchLabel]),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: Colors.black87),
              ),
              const SizedBox(height: 12),
              if (isPartiallyUsed)
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.amber.shade400),
                  ),
                  child: Text(
                    "cancel_batch_warning_partial".tr(),
                    style: TextStyle(
                        fontSize: 12,
                        color: Colors.black,
                        fontWeight: FontWeight.w500),
                  ),
                )
              else
                Text(
                  "cancel_batch_warning_full".tr(),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Colors.grey),
                ),
            ],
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
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              child: Text("Keep Batch".tr(),
                  style: TextStyle(color: Colors.black87)),
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF3f2e26),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              child: Text("confirm_cancel".tr()),
              onPressed: () async {
                Navigator.of(dialogContext).pop();

                if (mounted) {
                  ScaffoldMessenger.of(pageContext).showSnackBar(
                    SnackBar(
                        content: Text("adjusting_inventory".tr())),
                  );
                }

                await _sortingService.voidSession(session.id);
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
                    onDelete: () => _showVoidDialog(session),
                  );
                }

                if (_selectedQuality == "Low Grade") {
                  return SessionCard(
                    key: ValueKey(session.id),
                    session: session,
                    highlight: "low",
                    onDelete: () => _showVoidDialog(session),
                  );
                }

                return SessionCard(
                  key: ValueKey(session.id),
                  session: session,
                  onDelete: () => _showVoidDialog(session),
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
  String filterLabel = "filter".tr();
    if (_selectedYear != null)
      filterLabel = "year_filter_label".tr(args: [_selectedYear.toString()]);
    if (_selectedMonth != null) filterLabel = _selectedMonth!;
    if (_startDate != null && _endDate != null)
      filterLabel = "custom_range".tr();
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
                        Flexible(
                          child: Row(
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
                              Flexible(
                                child: Text(
                                  filterLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  softWrap: false,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: isFiltered
                                        ? Colors.white
                                        : const Color(0xFF3f2e26),
                                  ),
                                ),
                              ),
                            ],
                          ),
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
                              isQualityFiltered ? _selectedQuality! : "quality".tr(),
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

            // 1. Calculate safe padding for keyboard insertions
            final bottomInset = MediaQuery.of(context).viewInsets.bottom;

            return Padding(
              padding: EdgeInsets.only(bottom: bottomInset),
              // 2. Instead of Align, use an un-managed Container block inside a basic un-stretched layout
              child: SafeArea(
                child: Container(
                  // This margin creates the floating gap at the bottom and sides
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

  // --- Main Menu Page ---
  Widget _buildMainMenu(Function(int) goToPage) {
    return Column(
      mainAxisSize: MainAxisSize.min, // Strictly hug elements
      children: [
        const SizedBox(height: 0),
        _buildHandleBar(),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 15),
          child: Text("filter_by".tr(),
              style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF3f2e26))),
        ),
        _buildFilterListCard(
          icon: Icons.calendar_today_rounded,
          title: "Year".tr(),
          subtitle: "filter_by_year".tr(),
          onTap: () => goToPage(1),
        ),
        const SizedBox(height: 8),
        _buildFilterListCard(
          icon: Icons.calendar_month_rounded,
          title: "month".tr(),
          subtitle: "filter_by_month".tr(),
          onTap: () => goToPage(2),
        ),
        const SizedBox(height: 8),
        _buildFilterListCard(
          icon: Icons.date_range_rounded,
          title: "custom_range".tr(),
          subtitle: "select_date_range".tr(),
          onTap: () => goToPage(3),
        ),
      ],
    );
  }

// --- Year Selection Page ---
  Widget _buildYearSelectionPage(Function(int) goToPage) {
    return Column(
      mainAxisSize: MainAxisSize.min, // Hug content dynamically
      children: [
        _buildSubPageHeader("select_year".tr(), goToPage),
        GridView.builder(
          shrinkWrap: true, // Fixes infinite height calculation
          physics:
              const NeverScrollableScrollPhysics(), // Passes scroll behavior down to parent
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
      mainAxisSize: MainAxisSize.min, // Hug content dynamically
      children: [
        _buildSubPageHeader("select_month".tr(), goToPage),
        GridView.builder(
          shrinkWrap: true, // Fixes infinite height calculation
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

// --- Helper for the Header with Back Button ---
  Widget _buildSubPageHeader(String title, Function(int) goToPage) {
    return Padding(
      padding: const EdgeInsets.all(15),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
            onPressed: () => goToPage(0), // Direct leap back to menu index 0
          ),
          Expanded(
            child: Text(title,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 48),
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
                title: "High Grade",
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
                title: "Low Grade",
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

  // STEP 1: Show the initial request prompt dialog choice
  // 1. Keeps your name, but changes the style to a slide-up panel from the bottom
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
                  // CORRECT
                  margin: const EdgeInsets.only(bottom: 20),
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
                  "export_ata".tr(),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF3f2e26),
                  ),
                ),
                const SizedBox(height: 10),

                // Content text description
                Text(
                  "export_logs_description".tr(),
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
                          "Cancel".tr(),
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
                          "Export".tr(),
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
      _exportCsvFile(); // <-- Keeps your original name
    }
  }

  // 2. Writes the sorting data directly to the local folder pipeline
  Future<void> _exportCsvFile() async {
    try {
      List<List<dynamic>> rows = [];

      // HEADER SETUP
      rows.add([
        "Batch Code",
        "Timestamp",
        "Status",
        "High Grade Weight (kg)",
        "Low Grade Weight (kg)",
        "Used High Grade (kg)",
        "Used Low Grade (kg)",
        "Estimated Value (PHP)"
      ]);

      // DATA MAPPING
      for (var session in _filteredSessions) {
        rows.add([
          session.batchLabel,
          DateFormat('yyyy-MM-dd HH:mm:ss').format(session.timestamp),
          session.status,
          session.currentGoodWeight,
          session.currentLowWeight,
          session.usedGoodWeight,
          session.usedLowWeight,
          session.estimatedTotalValue,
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
          "sorting_logs_export_${DateTime.now().millisecondsSinceEpoch}.csv";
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
                  Text("logs_export_success".tr(),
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
                          label: Text("Open".tr()),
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
                              text: "logs_export_data".tr(),
                            );
                          },
                          icon: const Icon(Icons.share_rounded),
                          label: Text("Share".tr()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      "Done".tr(),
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

class _GoodOnlyView {
  final SortingSession session;
  _GoodOnlyView(this.session);
}

class _LowOnlyView {
  final SortingSession session;
  _LowOnlyView(this.session);
}


