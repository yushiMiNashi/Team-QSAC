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
        bottomNavigationBar: _buildBottomNavBar(),

        // --- Body with Bottom Nav Overlay ---
        body: _buildBodyContent());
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
      padding: const EdgeInsets.only(bottom: 20),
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
          _buildRecentLogs(context),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  // --- SECTION: Recent Logs (Responsive Version) ---
  Widget _buildRecentLogs(BuildContext context) {
    final finishedSessions =
        _sortingService.sessions.where((s) => !s.isInProcess).toList();

    finishedSessions.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    final recentSessions = finishedSessions.take(5).toList();

    if (recentSessions.isEmpty) return const SizedBox.shrink();

    final screenWidth = MediaQuery.of(context).size.width;

    // Adaptive padding for mobile / tablet
    final horizontalPadding = screenWidth >= 900
        ? screenWidth * 0.15
        : screenWidth >= 600
            ? screenWidth * 0.10
            : 15.0;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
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

          // Safe list rendering
          ListView.builder(
            itemCount: recentSessions.length,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemBuilder: (context, index) {
              return SessionCard(
                session: recentSessions[index],
              );
            },
          ),
        ],
      ),
    );
  }

  // --- SECTION: Today's Record Header ---
  // --- SECTION: Today's Record Header (Artisan Style + Original Background) ---
  Widget _buildTodaysRecord({
    required int totalBeans,
    required int totalGood,
    required int totalLow,
    required String goodWeight,
    required String lowWeight,
    required String sales,
  }) {
    // Exact Bean Colors
    const goodBeanColor = Color(0xFFD9A780);
    const lowBeanColor = Color(0xFF573826);

    return Padding(
      padding: const EdgeInsets.all(15),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius:
              BorderRadius.circular(15), // Updated to 15 to match Logs
          image: const DecorationImage(
            image: AssetImage('assets/background2.png'),
            fit: BoxFit.cover,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(
              20), // Slightly more padding for the bigger text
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
                    const SizedBox(height: 12),

                    // Main Count - Artisan Size
                    Text(
                      "$totalBeans ${'beans_sorted_suffix'.tr()}",
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18, // Increased
                          fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 10),

                    // Good Beans Row
                    _buildTodayArtisanRow(
                      circleColor: goodBeanColor,
                      label: "good_beans".tr(),
                      count: totalGood,
                      weight: goodWeight,
                    ),
                    const SizedBox(height: 4),

                    // Bad Beans Row
                    _buildTodayArtisanRow(
                      circleColor: lowBeanColor,
                      label: "bad_beans".tr(),
                      count: totalLow,
                      weight: lowWeight,
                    ),

                    const SizedBox(height: 10),
                    const Divider(color: Colors.white54, thickness: 2),
                    const SizedBox(height: 10),

                    // Estimate Row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "estimated_price".tr(),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w400),
                        ),
                        Text(
                          sales,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17, // Increased price visibility
                              fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Cacao Image Overlay
              Padding(
                padding: const EdgeInsets.only(top: 40, left: 10),
                child: SizedBox(
                  width: 100,
                  height: 100,
                  child: Image.asset('assets/cacao1.png', fit: BoxFit.contain),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Artisan-style Row for Home Page (Circle + Large Text)
  Widget _buildTodayArtisanRow({
    required Color circleColor,
    required String label,
    required int count,
    required String weight,
  }) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: circleColor,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white24, width: 1),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          count.toString(),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 19, // Artisan Size
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            "- ${weight}g $label",
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w400,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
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
        // Count
        SizedBox(
          width: 35, // Kept this small fixed width for basic number alignment
          child: Text(
            count.toString(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
          ),
        ),
        // Label - FIXED: Uses Expanded to fill space and prevent overflow
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
            overflow: TextOverflow.ellipsis, // Adds "..." if text is too long
            maxLines: 1,
          ),
        ),
        const SizedBox(width: 4),
        // Weight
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

  // --- SECTION: Quick Action Buttons (Fixed Grid Layout) ---
  Widget _buildQuickActions() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment:
            CrossAxisAlignment.start, // Aligns icons to the top if text wraps
        children: [
          // 1. Add Sales
          Expanded(
            child: _buildGridButton(
              label: "add_sales".tr(),
              icon: Icons.attach_money_outlined,
              iconColor: const Color(0xFF86543C),
              onTap: () {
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
          ),
          const SizedBox(width: 5), // Small gap between buttons

          // 2. Market Price
          Expanded(
            child: _buildGridButton(
              label: "market_price".tr(),
              icon: Icons.price_change,
              iconColor: const Color(0xFFDAAB80),
              onTap: () {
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
          ),
          const SizedBox(width: 5),

          // 3. Logs Data
          Expanded(
            child: _buildGridButton(
              label: "logs_data".tr(),
              icon: Icons.description,
              iconColor: const Color(0xFF8F5F4F),
              onTap: () {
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
          ),
          const SizedBox(width: 5),

          // 4. Devices
          Expanded(
            child: _buildGridButton(
              label: "devices".tr(),
              icon: Icons.router,
              iconColor: const Color(0xFFD1B9A6),
              onTap: () {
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
          ),
        ],
      ),
    );
  }

  // --- Helper for Quick Buttons ---
  // Widget _buildQuickButton(String label, Color color, VoidCallback onTap) {
  //   return GestureDetector(
  //     onTap: onTap,
  //     child: Container(
  //       padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
  //       margin: const EdgeInsets.only(right: 12),
  //       decoration: BoxDecoration(
  //           color: color, borderRadius: BorderRadius.circular(50)),
  //       child: Center(
  //         child: Text(label,
  //             style: const TextStyle(
  //                 color: Colors.white,
  //                 fontWeight: FontWeight.bold,
  //                 fontSize: 11)),
  //       ),
  //     ),
  //   );
  // }

  // --- NEW Helper for Grid Buttons (Circular Icon Style) ---
  Widget _buildGridButton({
    required String label,
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(
            vertical: 10, horizontal: 2), // Added horizontal padding
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
              ),
              child: Icon(
                icon,
                size: 29,
                color: iconColor,
              ),
            ),
            const SizedBox(height: 8),
            // Updated Text Widget
            Text(
              label,
              textAlign: TextAlign.center, // Center the text
              maxLines: 2, // Allow text to wrap to 2 lines
              overflow:
                  TextOverflow.ellipsis, // Add "..." if it's still too long
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Color(0xFF3f2e26),
                height: 1.1, // Tighter line height for wrapped text
              ),
            ),
          ],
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
            : SalesGraphWidget(
                salesList: _salesList
                    .map((sale) => sale
                        .map((key, value) => MapEntry(key, value.toString())))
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
        // Align to top so if one is taller, the other stays at the top
        crossAxisAlignment: CrossAxisAlignment.start,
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("estimate_price".tr(),
                style: const TextStyle(
                    color: Color(0xFF737373),
                    fontSize: 15,
                    fontWeight: FontWeight.w500)),
            const SizedBox(height: 10),
            Row(
              children: [
                // Expanded ensures the label wraps instead of pushing the price off
                Expanded(
                  child: Text("market_price_label".tr(),
                      style: const TextStyle(
                          fontSize: 12,
                          color: Color.fromARGB(221, 29, 29, 29))),
                ),
                const SizedBox(width: 4),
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
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 8),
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
                        color:
                            _estimatedPrice == 0 ? Colors.grey : Colors.black,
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
          ],
        ),
      ),
    );
  }

  // Sorting Graph Widget
  Widget _buildSortingCard() {
    return SizedBox(
      height:
          200, // <--- KEEP THIS. The graph needs a fixed height to avoid crashing.
      child: HomeSortingGraphWidget(sessions: _sortingService.sessions),
    );
  }

  // --- SECTION: Bottom Navigation Bar ---
  Widget _buildBottomNavBar() {
    return ClipRRect(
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
          BottomNavigationBarItem(icon: Icon(Icons.description), label: 'Logs'),
          BottomNavigationBarItem(
              icon: Icon(Icons.attach_money), label: 'Sales'),
          BottomNavigationBarItem(
              icon: Icon(Icons.settings), label: 'Settings'),
        ],
        elevation: 5,
      ),
    );
  }
}
