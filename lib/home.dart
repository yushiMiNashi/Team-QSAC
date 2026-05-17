import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:easy_localization/easy_localization.dart';
import 'inventory_service.dart';
import 'bean_metrics_widgets.dart';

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
import 'sorting_graph.dart';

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

  String _formatDynamicWeight(double weightInGrams) {
    if (weightInGrams >= 1000) {
      double kgValue = weightInGrams / 1000;
      return kgValue % 1 == 0
          ? '${kgValue.toStringAsFixed(0)} kg'
          : '${kgValue.toStringAsFixed(1)} kg';
    } else {
      return '${weightInGrams.toStringAsFixed(0)} g';
    }
  }

  String _calculatorSelectedQuality = 'Good';
  late String _badMarketPrice = "0";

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
    InventoryService.instance.refreshInventory();

    SharedPreferences.getInstance().then((prefs) {
      if (mounted) {
        setState(() {
          // Use the correct updated keys
          _marketPrice =
              prefs.getString('market_price_good') ?? widget.initialMarketPrice;
          _badMarketPrice = prefs.getString('market_price_bad') ?? "0";
          _calculatePrice(); // Recalculate with active values
        });
      }
    });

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
    if (!mounted) return;
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) {
        setState(() {
          // Use the correct updated keys
          _marketPrice =
              prefs.getString('market_price_good') ?? widget.initialMarketPrice;
          _badMarketPrice = prefs.getString('market_price_bad') ?? "0";
          _calculatePrice();
        });
      }
    });
  }

  /// Calculates the Estimated Price (Kilo Input * Market Price)
  /// Calculates the Estimated Price (Kilo Input * Selected Market Price)
  void _calculatePrice() {
    final kilo = double.tryParse(_kiloControllerHome.text) ?? 0.0; 
    
    // Choose the corresponding price depending on the active selector tab
    double activePricePerKg = 0.0;
    if (_calculatorSelectedQuality == 'Good') {
      activePricePerKg = double.tryParse(_marketPrice) ?? 0.0; 
    } else {
      activePricePerKg = double.tryParse(_badMarketPrice) ?? 0.0;
    }

    setState(() {
      _estimatedPrice = kilo * activePricePerKg; 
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
    if (index == 0) {
      // Re-load fresh prices from memory instantly when returning back to Home Tab
      SharedPreferences.getInstance().then((prefs) {
        if (mounted) {
          setState(() {
            _marketPrice = prefs.getString('market_price_good') ??
                widget.initialMarketPrice;
            _badMarketPrice = prefs.getString('market_price_bad') ?? "0";
            _calculatePrice();
          });
        }
      });
    }
    setState(() {
      _selectedIndex = index;
    });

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
      final marketPrice = prefs.getString('market_price_good') ?? "0";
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

    // NEW CLEAN CODE (FIXES ERROR)
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        children: [
          // 1. Today's Record Card (Conditional)
          if (todaySessions.isNotEmpty) ...[
            Builder(
              builder: (context) {
                // A. Accumulate weights for today
                double totalGoodWeightGrams = todaySessions.fold<double>(
                  0.0,
                  (sum, session) => sum + session.currentGoodWeight.abs(),
                );
                double totalBadWeightGrams = todaySessions.fold<double>(
                  0.0,
                  (sum, session) => sum + session.currentLowWeight.abs(),
                );

                // B. Calculate individual prices based on session market metrics (converting grams to kg)
                double currentMarketPriceValue =
                    double.tryParse(_marketPrice) ?? 0.0;
                double combinedTotalPrice = 0.0;

                for (var session in todaySessions) {
                  // Fall back to current market price if session custom fields are absent
                  double goodPrice =
                      (session.toJson()['price_good_at_session'] ??
                              currentMarketPriceValue)
                          .toDouble();
                  double badPrice = (session.toJson()['price_bad_at_session'] ??
                          currentMarketPriceValue)
                      .toDouble();

                  combinedTotalPrice +=
                      (session.currentGoodWeight.abs() / 1000.0) * goodPrice;
                  combinedTotalPrice +=
                      (session.currentLowWeight.abs() / 1000.0) * badPrice;
                }

                // C. Format the combined sum beautifully
                String totalCombinedSalesFormatted = NumberFormat.currency(
                  locale: 'en_PH',
                  symbol: '₱',
                  decimalDigits: 2,
                ).format(combinedTotalPrice);

                // D. Send accurate computed data down to the layout UI card
                return _buildTodaysRecord(
                  totalGoodWeightGrams: totalGoodWeightGrams,
                  totalBadWeightGrams: totalBadWeightGrams,
                  sales: totalCombinedSalesFormatted,
                );
              },
            ),
          ],

          if (todaySessions.isEmpty)
            const SizedBox(height: 15)
          else
            const SizedBox(height: 8),

          // 2. Quick Action Buttons
          _buildQuickActions(),
          const SizedBox(height: 20),

          _buildAvailableBeanSection(),
          const SizedBox(height: 15),

          // 3. Sales Graph Container
          _buildSalesContainer(),
          const SizedBox(height: 15),

          // 4. Estimation & Sorting Stats
          _buildEstimateAndStats(),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  // --- SECTION: Today's Record Header ---
  Widget _buildTodaysRecord({
    required double totalGoodWeightGrams,
    required double totalBadWeightGrams,
    required String sales,
  }) {
    // Exact Bean Colors matching your styling theme
    const goodBeanColor = Color(0xFFD9A780);
    const lowBeanColor = Color(0xFF573826);

    // Calculate total weight combined
    double combinedTotalWeightGrams =
        totalGoodWeightGrams + totalBadWeightGrams;

    // Helper inside the widget to handle clean dynamic weight string generation
    String formatWeight(double weightInGrams) {
      if (weightInGrams >= 1000) {
        double kgValue = weightInGrams / 1000;
        return kgValue % 1 == 0
            ? '${kgValue.toStringAsFixed(0)} kg'
            : '${kgValue.toStringAsFixed(1)} kg';
      } else {
        return '${weightInGrams.toStringAsFixed(0)} g';
      }
    }

    return Padding(
      padding: const EdgeInsets.all(15),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius:
              BorderRadius.circular(15), // Matches your Logs page rounding
          image: const DecorationImage(
            image: AssetImage('assets/background2.png'),
            fit: BoxFit.cover,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Stats Column Layout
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

                    // Main Total Weight Header Display (replaces raw bean counts)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        "${formatWeight(combinedTotalWeightGrams)} Total Weight",
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Good Beans Breakdown Row (Weights Only)
                    _buildTodayWeightArtisanRow(
                      circleColor: goodBeanColor,
                      label: "High Grade",
                      weightText: formatWeight(totalGoodWeightGrams),
                    ),
                    const SizedBox(height: 8),

                    // Bad Beans Breakdown Row (Weights Only)
                    _buildTodayWeightArtisanRow(
                      circleColor: lowBeanColor,
                      label: "Low Grade",
                      weightText: formatWeight(totalBadWeightGrams),
                    ),

                    const SizedBox(height: 12),
                    const Divider(color: Colors.white54, thickness: 1.5),
                    const SizedBox(height: 10),

                    // Total Estimated Price Row
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            "estimated_price".tr(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              sales,
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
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

  // Updated inner row layout helper designed to display weights cleanly without counts
  Widget _buildTodayWeightArtisanRow({
    required Color circleColor,
    required String label,
    required String weightText,
  }) {
    return Row(
      children: [
        Container(
          width: 13,
          height: 13,
          decoration: BoxDecoration(
            color: circleColor,
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white,
              width: 1,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            "$label:",
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              weightText,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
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

  // --- NEW Helper for Grid Buttons (Circular Icon Style) ---
  Widget _buildGridButton({
    required String label,
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    final screenWidth = MediaQuery.of(context).size.width;
    final iconCircleSize = screenWidth * 0.14;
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
              width: iconCircleSize.clamp(48, 60),
              height: iconCircleSize.clamp(48, 60),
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

 // The main container widget for this section
  Widget _buildAvailableBeanSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15),
      child: ListenableBuilder(
        listenable: InventoryService.instance,
        builder: (context, _) {
          final inv = InventoryService.instance;
          return BeanMetricsSection(
            goodWeight: inv.availableGoodWeightKg.toStringAsFixed(1),
            badWeight: inv.availableLowWeightKg.toStringAsFixed(1),
            goodHistoryValue: inv.goodHistoryValue,
            goodHistoryDesc: inv.goodHistoryDesc,
            badHistoryValue: inv.lowHistoryValue,
            badHistoryDesc: inv.lowHistoryDesc,
          );
        },
      ),
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String valueText,
    required String unitText,
    required String historyValue,
    required String historyDescription,
    required Color historyValueColor,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // IntrinsicHeight makes the Row children (the bar and the column)
          // the same height as the tallest child (the text column)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment:
                  CrossAxisAlignment.stretch, // 👈 Important: fills height
              children: [
                // 1. Accent Bar
                Container(
                  width: 4, // Slimmer bar to match the image
                  decoration: BoxDecoration(
                    color: accentColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 12),
                // 2. Text Column
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment
                        .center, // Centers text relative to bar
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 14,
                            fontWeight: FontWeight.w400),
                      ),
                      const SizedBox(
                          height: 2), // Tiny gap between label and weight
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              valueText,
                              style: const TextStyle(
                                  fontSize: 24, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(width: 4),
                            Text(unitText,
                                style: const TextStyle(
                                    fontSize: 16, color: Colors.black)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 👈 GAP ADJUSTMENT: Change this value to make the gap bigger or smaller
          const SizedBox(height: 10),

          Padding(
            padding:
                const EdgeInsets.only(left: 16), // Aligns with the text above
            child: RichText(
              text: TextSpan(
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                children: [
                  TextSpan(
                    text: historyValue,
                    style: TextStyle(color: historyValueColor),
                  ),
                  TextSpan(
                    text: historyDescription,
                    style: const TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- SECTION: Sales Graph ---
  Widget _buildSalesContainer() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15),
      child: Container(
        width: double.infinity,
        height: 280,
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          // 2. The Calculator Card takes full width below it
          _buildEstimateCard(),

          const SizedBox(height: 16),
          // 1. The Graph takes full width
          _buildSortingCard(),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  // Calculator Widget
  // Upgraded Full-Width Calculator Widget
  Widget _buildEstimateCard() {
    const Color activeGoodColor = Color(0xFFD9A780);
    const Color activeBadColor = Color(0xFF573826);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // HEADER TITLE
            Text(
              "Calculate Price",
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Color(0xFF737373),
              ),
            ),
            const SizedBox(height: 12),

            // 1. Quality Choice Selection (Comfortable Tap Targets!)
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        _calculatorSelectedQuality = 'Good';
                        _calculatePrice();
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          vertical: 12), // Spacious tap depth
                      decoration: BoxDecoration(
                        color: _calculatorSelectedQuality == 'Good'
                            ? activeGoodColor
                            : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Text(
                          "High Grade",
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: _calculatorSelectedQuality == 'Good'
                                ? Colors.white
                                : Color(0xFF737373),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        _calculatorSelectedQuality = 'Bad';
                        _calculatePrice();
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          vertical: 12), // Spacious tap depth
                      decoration: BoxDecoration(
                        color: _calculatorSelectedQuality == 'Bad'
                            ? activeBadColor
                            : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Text(
                          "Low Grade",
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: _calculatorSelectedQuality == 'Bad'
                                ? Colors.white
                                : Color(0xFF737373),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 2. Active Market Price Information Badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "market_price_label".tr(),
                  style: const TextStyle(fontSize: 13, color: Colors.black54),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    _calculatorSelectedQuality == 'Good'
                        ? "₱$_marketPrice / kg"
                        : "₱$_badMarketPrice / kg",
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF573826)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 3. Clean Text Form Input Field
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                border: Border.all(color: Colors.grey.shade200, width: 1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _kiloControllerHome,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d*')),
                      ],
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w500),
                      decoration: const InputDecoration(
                        hintText: "0",
                        hintStyle: TextStyle(color: Colors.grey, fontSize: 13),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  const Text(
                    "Kg",
                    style: TextStyle(
                        color: Colors.black45,
                        fontSize: 13,
                        fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 4. Premium Grand Total Calculation Display Box
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF4FBF7), // Subtle minty green match
                border: Border.all(color: const Color(0xFFE2F5EC)),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      "estimated_price".tr(),
                      style: const TextStyle(
                        color: Color(0xFF347A5C),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _estimatedPrice.toStringAsFixed(2),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF19B27A),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Text(
                              "PHP",
                              style: TextStyle(
                                color: Colors.black54,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Sorting Graph Widget
  // NEW UPDATED CODE WITH NEW COMPONENT HOOK
  Widget _buildSortingCard() {
    return Container(
      width: double.infinity,
      height:
          280, // Increased slightly to give the new fl_chart tooltips and side titles breathing room
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      // padding: const EdgeInsets.all(12),
      child: SortingGraphWidget(sessions: _sortingService.sessions),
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
