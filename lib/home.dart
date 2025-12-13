import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:easy_localization/easy_localization.dart';


// --- App Screens & Widgets ---
import 'logs.dart';
import 'sales.dart';
import 'settings.dart';
import 'marketPrice.dart';
import 'connectedDevice.dart';
import 'connectedDevicesDrawer.dart';
import 'session_card.dart';
import 'salesGraph.dart';
import 'home_sortingGraph.dart';

// --- Services ---
import 'sorting_service.dart';

class HomePage extends StatefulWidget {
  final String title;
  final String initialMarketPrice;

  const HomePage({
    super.key,
    required this.title,
    required this.initialMarketPrice,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  // ---------------------------------------------------------
  // 1. STATE VARIABLES
  // ---------------------------------------------------------

  // UI Keys & Controllers
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _kiloControllerHome = TextEditingController();

  // Navigation
  int _selectedIndex = 0;

  // Data & Calculations
  late String _marketPrice;
  double _estimatedPrice = 0.0;

  // Sales Data
  List<Map<String, dynamic>> _salesList = [];
  bool _isSalesLoading = true;

  // Service Instance
  final SortingService _sortingService = SortingService.instance;

  // ---------------------------------------------------------
  // 2. LIFECYCLE METHODS
  // ---------------------------------------------------------

  @override
  void initState() {
    super.initState();

    // Initialize Data
    _marketPrice = widget.initialMarketPrice;
    _calculatePrice();
    _loadSalesOnce();

    // Listeners
    _kiloControllerHome.addListener(_calculatePrice);
    _sortingService.addListener(_onDataChanged);
  }

  @override
  void dispose() {
    _kiloControllerHome.dispose();
    _sortingService.removeListener(_onDataChanged);
    super.dispose();
  }

  // ---------------------------------------------------------
  // 3. LOGIC & CALCULATIONS
  // ---------------------------------------------------------

  /// Listener callback to rebuild UI when sorting data changes via IoT
  void _onDataChanged() {
    if (mounted) setState(() {});
  }

  /// Calculates the Estimated Price (Kilo Input * Market Price)
  void _calculatePrice() {
    final kilo = double.tryParse(_kiloControllerHome.text) ?? 0.0;
    final marketPrice = double.tryParse(_marketPrice) ?? 0.0;
    setState(() {
      _estimatedPrice = kilo * marketPrice;
    });
  }

  /// Loads sales data from shared preferences (Optimized to run once)
  void _loadSalesOnce() async {
    if (SalesStorage().salesList.isEmpty) {
      await SalesStorage().loadSales();
    }
    if (mounted) {
      setState(() {
        _salesList = SalesStorage().salesList;
        _isSalesLoading = false;
      });
    }
  }

  /// Checks if a sorting session occurred today
  bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  /// Bottom Navigation Bar Handler
  void _onItemTapped(int index) async {
    if (index == 0) return; // Already on Home

    // Navigation Logic: Using PushReplacement to switch root pages
    if (index == 1) {
      await Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const LogsPage(),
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
      // Preload settings data before navigating
      SharedPreferences prefs = await SharedPreferences.getInstance();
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
  }

  // ---------------------------------------------------------
  // 4. UI BUILD - MAIN SCAFFOLD
  // ---------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      endDrawer: const ConnectedDevicesDrawer(),
      resizeToAvoidBottomInset: false,
      backgroundColor: const Color(0xFFe9e7e8),

      // --- AppBar ---
      appBar: AppBar(
        backgroundColor: const Color(0xFF3f2e26),
        automaticallyImplyLeading: false,
        title: Row(
          children: [
            Image.asset(
              'assets/app_icon.png',
              height: 35,
              width: 35,
            ),
            const SizedBox(width: 1),
            const Text(
              'QSAC',
              style: TextStyle(color: Colors.white, fontSize: 15),
            ),
          ],
        ),
        titleSpacing: 20.0,
        actions: [
          IconButton(
            icon: const Icon(Icons.menu),
            color: Colors.white,
            onPressed: () {
              _scaffoldKey.currentState?.openEndDrawer();
            },
          ),
          const SizedBox(width: 10),
        ],
      ),

      // --- Body with Bottom Nav Overlay ---
      body: Stack(
        children: [
          _buildBodyContent(), // The main scrollable content
          _buildBottomNavBar(), // Floating bottom nav
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // 5. HELPER WIDGETS (CONTENT SECTIONS)
  // ---------------------------------------------------------

  Widget _buildBodyContent() {
    // A. Filter Today's Sessions
    final allSessions = _sortingService.sessions;
    final todaySessions =
        allSessions.where((s) => _isToday(s.timestamp)).toList();

    // B. Calculate Totals for Today
    int totalBeans = 0;
    int totalGood = 0;
    int totalLow = 0;
    double totalGoodWeight = 0.0;
    double totalLowWeight = 0.0;
    double totalSales = 0.0;

    for (final session in todaySessions) {
      totalBeans += session.currentGoodCount + session.currentLowCount;
      totalGood += session.currentGoodCount;
      totalLow += session.currentLowCount;
      totalGoodWeight += session.currentGoodWeight;
      totalLowWeight += session.currentLowWeight;

      // Calculate sales based on weight * price
      totalSales += (session.currentGoodWeight / 1000.0) *
          session.marketPriceAtTimeOfSorting;
    }

    // C. Formatting
    final String formattedGoodWeight = totalGoodWeight.toStringAsFixed(1);
    final String formattedLowWeight = totalLowWeight.toStringAsFixed(1);
    final String formattedSales = NumberFormat.currency(
      locale: 'en_PH',
      symbol: '₱',
      decimalDigits: 2,
    ).format(totalSales);

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 100),
      child: Column(
        children: [
          // 1. Today's Record Card (Conditional)
          if (todaySessions.isNotEmpty)
            _buildTodaysRecord(
              totalBeans: totalBeans,
              totalGood: totalGood,
              totalLow: totalLow,
              goodWeight: formattedGoodWeight,
              lowWeight: formattedLowWeight,
              sales: formattedSales,
            ),

          if (todaySessions.isEmpty)
            const SizedBox(height: 15)
          else
            const SizedBox(height: 8),

          // 2. Quick Action Buttons
          _buildQuickActions(),
          const SizedBox(height: 20),

          // 3. Sales Graph Container
          _buildSalesContainer(),
          const SizedBox(height: 15),

          // 4. Estimation & Sorting Stats
          _buildEstimateAndStats(),
          const SizedBox(height: 20),

          // 5. Recent Activity Logs
          _buildRecentLogs(),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  // --- SECTION: Recent Logs ---
  Widget _buildRecentLogs() {
    final finishedSessions =
        _sortingService.sessions.where((s) => !s.isInProcess).toList();
    finishedSessions.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    final recentSessions = finishedSessions.take(5).toList();

    if (recentSessions.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "recent_logs".tr(),
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: Color(0xFF737373),
            ),
          ),
          const SizedBox(height: 10),
          Column(
            children: recentSessions.map((session) {
              return SessionCard(
                session: session,
                // Note: Slide-to-delete is disabled here (no onDelete passed)
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // --- SECTION: Today's Record Header ---
  Widget _buildTodaysRecord({
    required int totalBeans,
    required int totalGood,
    required int totalLow,
    required String goodWeight,
    required String lowWeight,
    required String sales,
  }) {
    return Padding(
      padding: const EdgeInsets.all(15),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          image: const DecorationImage(
            image: AssetImage('assets/background.png'),
            fit: BoxFit.cover,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Stats Column
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      "todays_record".tr(),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text("$totalBeans ${'beans_sorted_suffix'.tr()}",
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w500)),
                    const SizedBox(height: 8),
                    _buildTodayCountRow(
                      label: "good_beans".tr(),
                      count: totalGood,
                      weight: goodWeight,
                    ),
                    const SizedBox(height: 3),
                    _buildTodayCountRow(
                      label: "bad_beans".tr(),
                      count: totalLow,
                      weight: lowWeight,
                    ),
                    const SizedBox(height: 12),
                    const Divider(color: Colors.white, thickness: 0.8),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        SizedBox(
                          width: 135,
                          child: Text(
                            "estimated_price".tr(),
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w400),
                          ),
                        ),
                        Text(
                          sales,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Cacao Image
              Padding(
                padding: const EdgeInsets.only(top: 30, right: 15),
                child: SizedBox(
                  width: 110,
                  height: 110,
                  child: Image.asset('assets/cacao1.png', fit: BoxFit.contain),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- Helper for Today's Record Row ---
  Widget _buildTodayCountRow({
    required String label,
    required int count,
    required String weight,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 35,
          child: Text(
            count.toString(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
          ),
        ),
        SizedBox(
          width: 100,
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
          ),
        ),
        Text(
          "- ${weight}g",
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w400,
          ),
        ),
      ],
    );
  }

  // --- SECTION: Quick Action Buttons (Horizontal Scroll) ---
  Widget _buildQuickActions() {
    return SizedBox(
      height: 33,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            const SizedBox(width: 20),
            // Add Sales
            _buildQuickButton(
              "add_sales".tr(),
              const Color(0xFF86543C),
              () {
                Navigator.pushReplacement(
                  context,
                  PageRouteBuilder(
                    pageBuilder: (_, __, ___) =>
                        const SalesPage(openAddDialog: true),
                    transitionDuration: Duration.zero,
                    reverseTransitionDuration: Duration.zero,
                  ),
                );
              },
            ),
            // Market Price
            _buildQuickButton(
              "market_price".tr(),
              const Color(0xFFDAAB80),
              () {
                Navigator.push(
                  context,
                  PageRouteBuilder(
                    pageBuilder: (context, animation, secondaryAnimation) =>
                        MarketPricePage(
                      initialPrice: _marketPrice,
                      onPriceChanged: (newPrice) {
                        setState(() => _marketPrice = newPrice);
                      },
                    ),
                    transitionDuration: Duration.zero,
                    reverseTransitionDuration: Duration.zero,
                  ),
                );
              },
            ),
            // Logs Data
            _buildQuickButton(
              "logs_data".tr(),
              const Color(0xFF8F5F4F),
              () {
                Navigator.pushReplacement(
                  context,
                  PageRouteBuilder(
                    pageBuilder: (_, __, ___) => const LogsPage(),
                    transitionDuration: Duration.zero,
                    reverseTransitionDuration: Duration.zero,
                  ),
                );
              },
            ),
            // Devices
            _buildQuickButton(
              "devices".tr(),
              const Color(0xFFD1B9A6),
              () {
                Navigator.push(
                  context,
                  PageRouteBuilder(
                    pageBuilder: (_, __, ___) => const ConnectedDevicePage(),
                    transitionDuration: Duration.zero,
                    reverseTransitionDuration: Duration.zero,
                  ),
                );
              },
            ),
            // User Guide
            _buildQuickButton(
              "user_guide".tr(),
              const Color(0xFF573826),
              () {},
            ),
            const SizedBox(width: 16),
          ],
        ),
      ),
    );
  }

  // --- Helper for Quick Buttons ---
  Widget _buildQuickButton(String label, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
            color: color, borderRadius: BorderRadius.circular(50)),
        child: Center(
          child: Text(label,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 11)),
        ),
      ),
    );
  }

  // --- SECTION: Sales Graph ---
  Widget _buildSalesContainer() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15),
      child: Container(
        width: double.infinity,
        height: 250,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
        ),
        child: _isSalesLoading
            ? const Center(child: CircularProgressIndicator())
            : _salesList.isEmpty
                ? Center(child: Text("no_sales_data".tr()))
                : SalesGraphWidget(
                    salesList: _salesList
                        .map((sale) => sale.map(
                            (key, value) => MapEntry(key, value.toString())))
                        .toList(),
                    maxY: 5000,
                  ),
      ),
    );
  }

  // --- SECTION: Estimate Calculator & Sorting Graph ---
  Widget _buildEstimateAndStats() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15),
      child: Row(
        children: [
          Expanded(child: _buildEstimateCard()),
          const SizedBox(width: 10),
          Expanded(child: _buildSortingCard()),
        ],
      ),
    );
  }

  // Calculator Widget
  Widget _buildEstimateCard() {
    return Container(
      height: 200,
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text("estimate_price".tr(),
              style: const TextStyle(
                  color: Color(0xFF737373),
                  fontSize: 15,
                  fontWeight: FontWeight.w500)),
          const SizedBox(height: 10),
          Row(
            children: [
              Text("market_price_label".tr(),
                  style: const TextStyle(
                      fontSize: 12, color: Color.fromARGB(221, 29, 29, 29))),
              const Spacer(),
              Text(
                "$_marketPrice/kg",
                style: const TextStyle(
                    fontSize: 13, color: Color.fromARGB(221, 29, 29, 29)),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
                border: Border.all(color: Colors.grey, width: 1),
                borderRadius: BorderRadius.circular(8)),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _kiloControllerHome,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      hintText: "0",
                      hintStyle: TextStyle(color: Colors.grey),
                      border: InputBorder.none,
                    ),
                  ),
                ),
                const Text("kg",
                    style: TextStyle(
                        color: Colors.black54, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
          const SizedBox(height: 5),
          Container(
            width: double.infinity,
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade400, width: 1),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    _estimatedPrice == 0
                        ? "0"
                        : _estimatedPrice.toStringAsFixed(2),
                    style: TextStyle(
                      color: _estimatedPrice == 0 ? Colors.grey : Colors.black,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 6),
                const Text("PHP",
                    style: TextStyle(
                        color: Colors.black54, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  // Sorting Graph Widget
  Widget _buildSortingCard() {
    return SizedBox(
      height: 200,
      child: HomeSortingGraphWidget(sessions: _sortingService.sessions),
    );
  }

  // --- SECTION: Bottom Navigation Bar ---
  Widget _buildBottomNavBar() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: ClipRRect(
        child: BottomNavigationBar(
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
                icon: Icon(Icons.description), label: 'Logs'),
            BottomNavigationBarItem(
                icon: Icon(Icons.attach_money), label: 'Sales'),
            BottomNavigationBarItem(
                icon: Icon(Icons.settings), label: 'Settings'),
          ],
          elevation: 5,
        ),
      ),
    );
  }
}
