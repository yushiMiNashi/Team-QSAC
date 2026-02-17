import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:easy_localization/easy_localization.dart';

class SalesGraphWidget extends StatelessWidget {
  final List<Map<String, String>> salesList;
  final double maxY;

  const SalesGraphWidget({
    super.key,
    required this.salesList,
    this.maxY = 5000,
  });

  // ---------------------------------------------------------
  // 1. HELPER FUNCTIONS (DATA LOGIC)
  // ---------------------------------------------------------

  /// Calculates the difference in total sales between the latest two months
  double _getMonthlyChange(List<Map<String, String>> filteredSales) {
    if (filteredSales.isEmpty) return 0;

    final grouped = _groupSalesByMonthYear(filteredSales);
    // Need at least 2 months to compare
    if (grouped.length < 2) return 0;

    final latestMonth = grouped.keys.first;
    final previousMonth = grouped.keys.elementAt(1);

    double latestTotal = grouped[latestMonth]!
        .map((sale) => double.tryParse(sale['price'] ?? '0') ?? 0)
        .reduce((a, b) => a + b);

    double previousTotal = grouped[previousMonth]!
        .map((sale) => double.tryParse(sale['price'] ?? '0') ?? 0)
        .reduce((a, b) => a + b);

    return latestTotal - previousTotal;
  }

  /// Groups raw sales data into "Month Year" buckets
  Map<String, List<Map<String, String>>> _groupSalesByMonthYear(
      List<Map<String, String>> salesList) {
    final Map<String, List<Map<String, String>>> grouped = {};

    for (var sale in salesList) {
      try {
        final date = DateTime.parse(sale['date']!);
        final key = DateFormat('MMMM yyyy').format(date);
        grouped.putIfAbsent(key, () => []);
        grouped[key]!.add(sale);
      } catch (_) {}
    }

    // Sort keys so the latest month is first
    final sortedKeys = grouped.keys.toList()
      ..sort((a, b) {
        final dateA = DateFormat('MMMM yyyy').parse(a);
        final dateB = DateFormat('MMMM yyyy').parse(b);
        return dateB.compareTo(dateA);
      });

    return {for (var k in sortedKeys) k: grouped[k]!};
  }

  // ---------------------------------------------------------
  // 2. UI BUILD
  // ---------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    // --- A. Data Preparation ---

    // Sort all sales by date (Oldest -> Newest) for the graph X-axis
    final sortedSales = List<Map<String, String>>.from(salesList)
      ..sort((a, b) =>
          DateTime.parse(a['date']!).compareTo(DateTime.parse(b['date']!)));

    // Take only the last 7 entries for display
    final latestSales = sortedSales.length > 7
        ? sortedSales.sublist(sortedSales.length - 7)
        : sortedSales;

    // Calculate Change Indicators
    final double changeAmount = _getMonthlyChange(salesList);
    final bool isIncrease = changeAmount >= 0;

    // --- B. Dynamic Scale Calculation ---

    // 1. Find highest price in the visible dataset
    double maxDataValue = 0;
    for (var sale in latestSales) {
      double price = double.tryParse(sale['price'] ?? '0') ?? 0;
      if (price > maxDataValue) {
        maxDataValue = price;
      }
    }

    // 2. Set Max Y with 20% buffer (or default to widget.maxY)
    double dynamicMaxY = maxDataValue > 0 ? maxDataValue * 1.2 : maxY;

    // 3. Set Interval (Targeting ~5 grid lines)
    double dynamicInterval = dynamicMaxY / 5;
    if (dynamicInterval == 0) dynamicInterval = 1000;

    // --- C. Widget Structure ---

    return Container(
      width: double.infinity,
      height: 250,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row (Title + Percentage Badge)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "sales_header".tr(),
                style: const TextStyle(
                    color: Color(0xFF737373),
                    fontSize: 16,
                    fontWeight: FontWeight.w500),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isIncrease
                      ? const Color(0xFFCAF4E4) // Green bg
                      : const Color(0xFFF4CACA), // Red bg
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Row(
                  children: [
                    RotatedBox(
                      quarterTurns: isIncrease ? 0 : 1,
                      child: Icon(
                        Icons.arrow_outward_sharp,
                        color: isIncrease
                            ? const Color(0xFF19B27A)
                            : const Color(0xFFB21919),
                        size: 17,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Text(
                      "${isIncrease ? '+' : ''}${NumberFormat.currency(symbol: '₱', decimalDigits: 0).format(changeAmount)}",
                      style: TextStyle(
                        color: isIncrease
                            ? const Color(0xFF19B27A)
                            : const Color(0xFFB21919),
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Bar Chart
          Expanded(
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: dynamicMaxY,
                minY: 0,

                // Grid Lines
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: dynamicInterval,
                  getDrawingHorizontalLine: (value) =>
                      FlLine(color: Colors.grey[300], strokeWidth: 1),
                ),

                // Axis Titles
                titlesData: FlTitlesData(
                  // Left Axis (Prices)
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: dynamicInterval,
                      reservedSize: 40,
                      getTitlesWidget: (value, _) => Text(
                        '${value.toInt()}',
                        style: const TextStyle(color: Colors.grey, fontSize: 9),
                      ),
                    ),
                  ),
                  // Bottom Axis (Dates)
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, _) {
                        if (value.toInt() >= 0 &&
                            value.toInt() < latestSales.length) {
                          final sale = latestSales[value.toInt()];
                          final isLatest =
                              value.toInt() == latestSales.length - 1;
                          return Text(
                            DateFormat('MM/dd')
                                .format(DateTime.parse(sale['date']!)),
                            style: TextStyle(
                              color: isLatest ? Colors.black : Colors.grey,
                              fontWeight: isLatest
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              fontSize: 9,
                            ),
                          );
                        }
                        return const Text('');
                      },
                    ),
                  ),
                  // Hide Top/Right
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                ),

                // Borders
                borderData: FlBorderData(
                  show: true,
                  border: Border(
                    left: BorderSide(color: Colors.grey[400]!),
                    top: BorderSide(color: Colors.grey[200]!),
                    right: const BorderSide(color: Colors.transparent),
                    bottom: BorderSide(color: Colors.grey[400]!, width: 1.5),
                  ),
                ),

                // Tooltips
                barTouchData: BarTouchData(
                  enabled: true,
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (group) => const Color(0xFF86543C),
                    getTooltipItem: (group, groupIndex, rod, rodIndex) =>
                        BarTooltipItem(
                      NumberFormat.currency(symbol: '₱', decimalDigits: 0)
                          .format(rod.toY),
                      const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),

                // The Actual Bars
                barGroups: List.generate(latestSales.length, (index) {
                  final sale = latestSales[index];
                  final price = double.tryParse(sale['price'] ?? '0') ?? 0;
                  final isLatest = index == latestSales.length - 1;

                  return BarChartGroupData(
                    x: index,
                    barRods: [
                      BarChartRodData(
                        toY: price > dynamicMaxY ? dynamicMaxY : price,
                        color: isLatest
                            ? const Color(0xFF573826) // Dark for latest
                            : const Color(0xFFC9B7AB), // Light for others
                        width: 33,
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(5),
                          topRight: Radius.circular(5),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
