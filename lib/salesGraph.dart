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
  // 1. DATA GROUPING LOGIC FOR STACKED ENTRIES
  // ---------------------------------------------------------

  // Custom container class to merge records of the same date
  Map<String, _DailyStackedData> _aggregateSalesByDate(
      List<Map<String, String>> rawSales) {
    final Map<String, _DailyStackedData> map = {};

    for (var sale in rawSales) {
      final String? dateStr = sale['date'];
      if (dateStr == null) continue;

      final double price = double.tryParse(sale['price'] ?? '0') ?? 0;
      final String quality = (sale['quality'] ?? 'Good').toLowerCase();

      // Ensure we have a bucket initialized for this calendar day
      if (!map.containsKey(dateStr)) {
        map[dateStr] = _DailyStackedData(dateString: dateStr);
      }

      if (quality.contains('bad') || quality.contains('low')) {
        map[dateStr]!.badSales += price;
      } else {
        map[dateStr]!.goodSales += price;
      }
    }
    return map;
  }

  double _getMonthlyChange(List<Map<String, String>> filteredSales) {
    if (filteredSales.isEmpty) return 0;
    final grouped = _groupSalesByMonthYear(filteredSales);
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
    // 1. Group records sharing matching calendar dates together
    final aggregatedMap = _aggregateSalesByDate(salesList);

    // 2. Sort the unique dates chronologically (Oldest -> Newest)
    final sortedDates = aggregatedMap.keys.toList()
      ..sort((a, b) => DateTime.parse(a).compareTo(DateTime.parse(b)));

    // 3. Keep only the last 7 unique days for chart space limits
    final chartDays = sortedDates.length > 7
        ? sortedDates.sublist(sortedDates.length - 7)
        : sortedDates;

    final double changeAmount = _getMonthlyChange(salesList);
    final bool isIncrease = changeAmount >= 0;

    // 4. Calculate responsive dynamic height limits using combined totals
    double maxDataValue = 0;
    for (var dateKey in chartDays) {
      final dayData = aggregatedMap[dateKey]!;
      if (dayData.totalCombined > maxDataValue) {
        maxDataValue = dayData.totalCombined;
      }
    }

    double dynamicMaxY = maxDataValue > 0 ? maxDataValue * 1.2 : maxY;
    double dynamicInterval = dynamicMaxY / 5;
    if (dynamicInterval == 0) dynamicInterval = 1000;

    return Container(
      width: double.infinity,
      height:
          280, // Extended height slightly to accommodate the bottom color key
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Summary Row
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
                      ? const Color(0xFFCAF4E4)
                      : const Color(0xFFF4CACA),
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

          // Main Stacked Chart Container
          Expanded(
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: dynamicMaxY,
                minY: 0,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: dynamicInterval,
                  getDrawingHorizontalLine: (value) =>
                      FlLine(color: Colors.grey[300], strokeWidth: 1),
                ),
                titlesData: FlTitlesData(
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
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, _) {
                        int index = value.toInt();
                        if (index >= 0 && index < chartDays.length) {
                          final dateString = chartDays[index];
                          final isLatest = index == chartDays.length - 1;
                          return Text(
                            DateFormat('MM/dd')
                                .format(DateTime.parse(dateString)),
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
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                ),
                borderData: FlBorderData(
                  show: true,
                  border: Border(
                    left: BorderSide(color: Colors.grey[400]!),
                    top: BorderSide(color: Colors.grey[200]!),
                    right: const BorderSide(color: Colors.transparent),
                    bottom: BorderSide(color: Colors.grey[400]!, width: 1.5),
                  ),
                ),
                barTouchData: BarTouchData(
                  enabled: true,
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (group) => const Color(0xFF86543C),
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final dayData = aggregatedMap[chartDays[groupIndex]]!;
                      return BarTooltipItem(
                        "Total: ₱${dayData.totalCombined.toStringAsFixed(0)}\n"
                        "High: ₱${dayData.goodSales.toStringAsFixed(0)}\n"
                        "Low: ₱${dayData.badSales.toStringAsFixed(0)}",
                        const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 11),
                      );
                    },
                  ),
                ),

                // GENERATING TRUE STACKED BARS HERE
                barGroups: List.generate(chartDays.length, (index) {
                  final String dateKey = chartDays[index];
                  final _DailyStackedData dayData = aggregatedMap[dateKey]!;

                  return BarChartGroupData(
                    x: index,
                    barRods: [
                      BarChartRodData(
                        toY: dayData.totalCombined > dynamicMaxY
                            ? dynamicMaxY
                            : dayData.totalCombined,
                        width: 30,
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(5),
                          topRight: Radius.circular(5),
                        ),
                        // Using uniform colors across all bars
                        rodStackItems: [
                          // 1. Draw Bad Beans first (at the bottom) starting from 0
                          BarChartRodStackItem(
                            0,
                            dayData.badSales,
                            const Color(0xFF573826), // Bad Beans color
                          ),
                          // 2. Draw Good Beans on top of Bad Beans
                          BarChartRodStackItem(
                            dayData.badSales,
                            dayData.totalCombined,
                            const Color(0xFFD9A780), // Good Beans color
                          ),
                        ],
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),

          const SizedBox(height: 5),

          // Color Label Legend
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildLegendItem("High Grade", const Color(0xFFD9A780)),
              const SizedBox(width: 24),
              _buildLegendItem("Low Grade", const Color(0xFF573826)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(String label, Color color) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF737373),
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

// Simple logic state helper to keep track of combined totals per day
class _DailyStackedData {
  final String dateString;
  double goodSales = 0;
  double badSales = 0;

  _DailyStackedData({required this.dateString});

  double get totalCombined => goodSales + badSales;
}
