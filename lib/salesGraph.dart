import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:easy_localization/easy_localization.dart';

class SalesGraphWidget extends StatelessWidget {
  final List<Map<String, String>> salesList;
  final double maxY;
  final String? compareMonthA; // Added for comparison tracking
  final String? compareMonthB; // Added for comparison tracking

  const SalesGraphWidget({
    super.key,
    required this.salesList,
    this.maxY = 5000,
    this.compareMonthA,
    this.compareMonthB,
  });

  // ---------------------------------------------------------
  // 1. DATA GROUPING LOGIC FOR STACKED ENTRIES
  // ---------------------------------------------------------

  Map<String, _DailyStackedData> _aggregateSalesByDate(
      List<Map<String, String>> rawSales) {
    final Map<String, _DailyStackedData> map = {};

    for (var sale in rawSales) {
      final String? dateStr = sale['date'];
      if (dateStr == null) continue;

      String dayKey = dateStr;
      if (dateStr.contains(' ')) {
        dayKey = dateStr.split(' ')[0];
      }

      final double price = double.tryParse(sale['price'] ?? '0') ?? 0;
      final String quality = (sale['quality'] ?? 'Good').toLowerCase();

      if (!map.containsKey(dayKey)) {
        map[dayKey] = _DailyStackedData(dateString: dayKey);
      }

      if (quality.contains('bad') || quality.contains('low')) {
        map[dayKey]!.badSales += price;
      } else {
        map[dayKey]!.goodSales += price;
      }
    }
    return map;
  }

  _DailyStackedData _calculateMonthData(
      String monthKey, List<Map<String, String>> rawSales) {
    final parts = monthKey.split('-');
    final targetMonth = int.parse(parts[0]);
    final targetYear = int.parse(parts[1]);

    final data = _DailyStackedData(dateString: monthKey);

    for (var sale in rawSales) {
      final dateStr = sale['date'];
      if (dateStr == null) continue;
      final d = DateTime.tryParse(dateStr);
      if (d == null) continue;

      if (d.month == targetMonth && d.year == targetYear) {
        final price = double.tryParse(sale['price'] ?? '0') ?? 0.0;
        final quality = (sale['quality'] ?? 'Good').toLowerCase();

        if (quality.contains('bad') || quality.contains('low')) {
          data.badSales += price;
        } else {
          data.goodSales += price;
        }
      }
    }
    return data;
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

  String _formatMonthLabel(String key) {
    final parts = key.split('-');
    final month = int.parse(parts[0]);
    final year = parts[1];
    return "${tr('months.$month')} $year";
  }

  // ---------------------------------------------------------
  // 2. UI BUILD
  // ---------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final bool isComparing = compareMonthA != null && compareMonthB != null;

    double dynamicMaxY = maxY;
    List<BarChartGroupData> barGroups = [];
    List<String> displayLabels = [];
    late Map<String, _DailyStackedData> comparisonDataMap;

    if (isComparing) {
      final dataA = _calculateMonthData(compareMonthA!, salesList);
      final dataB = _calculateMonthData(compareMonthB!, salesList);

      comparisonDataMap = {
        compareMonthA!: dataA,
        compareMonthB!: dataB,
      };

      // Set max Y threshold based on the higher single separate bar value to fit comfortably
      double maxSingleBar = [
        dataA.goodSales,
        dataA.badSales,
        dataB.goodSales,
        dataB.badSales
      ].reduce((curr, next) => curr > next ? curr : next);

      dynamicMaxY = maxSingleBar > 0 ? maxSingleBar * 1.2 : maxY;
      displayLabels = [compareMonthA!, compareMonthB!];

      // Double Bar Configuration: Separate rods side-by-side keeping original width (30) and shape
      barGroups = [
        BarChartGroupData(
          x: 0,
          barsSpace: 6,
          barRods: [
            BarChartRodData(
              toY: dataA.badSales > dynamicMaxY ? dynamicMaxY : dataA.badSales,
              width: 30, // Exact original width shape preserved
              color: const Color(0xFF573826), // Low Grade
              borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(5), topRight: Radius.circular(5)),
            ),
            BarChartRodData(
              toY:
                  dataA.goodSales > dynamicMaxY ? dynamicMaxY : dataA.goodSales,
              width: 30, // Exact original width shape preserved
              color: const Color(0xFFD9A780), // High Grade
              borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(5), topRight: Radius.circular(5)),
            ),
          ],
        ),
        BarChartGroupData(
          x: 1,
          barsSpace: 6,
          barRods: [
            BarChartRodData(
              toY: dataB.badSales > dynamicMaxY ? dynamicMaxY : dataB.badSales,
              width: 30, // Exact original width shape preserved
              color: const Color(0xFF573826), // Low Grade
              borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(5), topRight: Radius.circular(5)),
            ),
            BarChartRodData(
              toY:
                  dataB.goodSales > dynamicMaxY ? dynamicMaxY : dataB.goodSales,
              width: 30, // Exact original width shape preserved
              color: const Color(0xFFD9A780), // High Grade
              borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(5), topRight: Radius.circular(5)),
            ),
          ],
        ),
      ];
    } else {
      // Normal Stacked Bar Setup
      final aggregatedMap = _aggregateSalesByDate(salesList);
      final sortedDates = aggregatedMap.keys.toList()
        ..sort((a, b) => DateTime.parse(a).compareTo(DateTime.parse(b)));

      final chartDays = sortedDates.length > 7
          ? sortedDates.sublist(sortedDates.length - 7)
          : sortedDates;

      displayLabels = chartDays;

      double maxDataValue = 0;
      for (var dateKey in chartDays) {
        final dayData = aggregatedMap[dateKey]!;
        if (dayData.totalCombined > maxDataValue) {
          maxDataValue = dayData.totalCombined;
        }
      }

      dynamicMaxY = maxDataValue > 0 ? maxDataValue * 1.2 : maxY;

      barGroups = List.generate(chartDays.length, (index) {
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
                  topLeft: Radius.circular(5), topRight: Radius.circular(5)),
              rodStackItems: [
                BarChartRodStackItem(
                    0, dayData.badSales, const Color(0xFF573826)),
                BarChartRodStackItem(dayData.badSales, dayData.totalCombined,
                    const Color(0xFFD9A780)),
              ],
            ),
          ],
        );
      });
    }

    double dynamicInterval = dynamicMaxY / 5;
    if (dynamicInterval == 0) dynamicInterval = 1000;

    final double changeAmount = _getMonthlyChange(salesList);
    final bool isIncrease = changeAmount >= 0;

    return Container(
      width: double.infinity,
      height: 280,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isComparing
                    ? "comparison_graph_header".tr()
                    : "sales_header".tr(),
                style: const TextStyle(
                    color: Color(0xFF737373),
                    fontSize: 16,
                    fontWeight: FontWeight.w500),
              ),
              if (!isComparing)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                        if (index >= 0 && index < displayLabels.length) {
                          if (isComparing) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 4.0),
                              child: Text(
                                _formatMonthLabel(displayLabels[index]),
                                style: const TextStyle(
                                    color: Colors.black,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 9),
                              ),
                            );
                          } else {
                            final dateString = displayLabels[index];
                            final isLatest = index == displayLabels.length - 1;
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
                      final data = isComparing
                          ? comparisonDataMap[displayLabels[groupIndex]]!
                          : _aggregateSalesByDate(
                              salesList)[displayLabels[groupIndex]]!;
                      return BarTooltipItem(
                        "Total: ₱${data.totalCombined.toStringAsFixed(0)}\n"
                        "High: ₱${data.goodSales.toStringAsFixed(0)}\n"
                        "Low: ₱${data.badSales.toStringAsFixed(0)}",
                        const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 11),
                      );
                    },
                  ),
                ),
                barGroups: barGroups,
              ),
            ),
          ),
          const SizedBox(height: 5),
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

class _DailyStackedData {
  final String dateString;
  double goodSales = 0;
  double badSales = 0;

  _DailyStackedData({required this.dateString});

  double get totalCombined => goodSales + badSales;
}
