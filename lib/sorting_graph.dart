import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'sorting_service.dart';
import 'package:easy_localization/easy_localization.dart';

/// Helper class to combine metrics for sessions sharing the exact same day
class DailySortingData {
  final DateTime date;
  double totalGoodWeight;
  double totalLowWeight;

  DailySortingData({
    required this.date,
    required this.totalGoodWeight,
    required this.totalLowWeight,
  });
}

class SortingGraphWidget extends StatelessWidget {
  final List<SortingSession> sessions;

  final String? compareMonthA;
  final String? compareMonthB;

  const SortingGraphWidget({
    super.key,
    required this.sessions,
    this.compareMonthA,
    this.compareMonthB,
  });

  // Dynamic weight formatter helper to show 'g' or 'kg' cleanly on tooltips and labels
  String _formatWeight(double weightInGrams) {
    if (weightInGrams >= 1000) {
      double kgValue = weightInGrams / 1000;
      return kgValue % 1 == 0
          ? '${kgValue.toStringAsFixed(0)} kg'
          : '${kgValue.toStringAsFixed(1)} kg';
    } else {
      return '${weightInGrams.toStringAsFixed(0)} g';
    }
  }

  String _getMonthName(int month) {
    const names = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];
    return names[month - 1];
  }

  int _getMonthNumber(String monthName) {
    const names = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];
    // Case-insensitive match, also handles 3-letter abbreviations
    final idx = names.indexWhere((n) =>
        n.toLowerCase().startsWith(monthName.toLowerCase().substring(0, 3)));
    return idx == -1 ? 0 : idx + 1;
  }

  @override
  Widget build(BuildContext context) {
    // ---------------------------------------------------------
    // 1. DATA PREPARATION & DAILY AGGREGATION
    // ---------------------------------------------------------

    final bool isCompareMode = compareMonthA != null && compareMonthB != null;

    if (isCompareMode) {
      return _buildCompareGraph(context, compareMonthA!, compareMonthB!);
    }

    if (sessions.isEmpty) {
      return const SizedBox(
        height: 250,
        child: Center(child: Text("No data available")),
      );
    }

    // Group and aggregate records that have the exact same date (yyyy-MM-dd)
    final Map<String, DailySortingData> dailyMap = {};
    for (var session in sessions) {
      final dateKey = DateFormat('yyyy-MM-dd').format(session.timestamp);
      if (dailyMap.containsKey(dateKey)) {
        dailyMap[dateKey]!.totalGoodWeight += session.currentGoodWeight.abs();
        dailyMap[dateKey]!.totalLowWeight += session.currentLowWeight.abs();
      } else {
        dailyMap[dateKey] = DailySortingData(
          date: session.timestamp,
          totalGoodWeight: session.currentGoodWeight.abs(),
          totalLowWeight: session.currentLowWeight.abs(),
        );
      }
    }

    // Sort days chronologically descending (Newest first) for trending stats
    final List<DailySortingData> sortedDays = dailyMap.values.toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    double percentageChange = 0.0;
    bool isIncrease = true;

    // Calculate percentage change trend using aggregated weight metrics of the last two active days
    if (sortedDays.length >= 2) {
      final currentGood = sortedDays[0].totalGoodWeight;
      final previousGood = sortedDays[1].totalGoodWeight;
      percentageChange = previousGood == 0
          ? (currentGood > 0 ? 100.0 : 0.0)
          : ((currentGood - previousGood) / previousGood) * 100;
      isIncrease = percentageChange >= 0;
    }

    // Prepare ascending list for the graph display (Oldest first, limited to last 6 unique active days)
    List<DailySortingData> daysForGraph = sortedDays.length > 6
        ? sortedDays.sublist(0, 6).reversed.toList()
        : sortedDays.reversed.toList();

    // Determine highest peak value among aggregated weights to scale the Y-axis
    double maxDataValue = 0;
    for (var d in daysForGraph) {
      if (d.totalGoodWeight > maxDataValue) {
        maxDataValue = d.totalGoodWeight;
      }
      if (d.totalLowWeight > maxDataValue) {
        maxDataValue = d.totalLowWeight;
      }
    }

    double maxY = (maxDataValue * 1.2).ceilToDouble();
    if (maxY < 10) maxY = 10;
    double interval = maxY / 4;
    if (interval == 0) interval = 1;

    const Color goodBeansColor = Color(0xFFD9A780);
    const Color lowQualityBeansColor = Color(0xFF573826);

    // ---------------------------------------------------------
    // 2. UI BUILD (Wrapped in RepaintBoundary)
    // ---------------------------------------------------------
    return RepaintBoundary(
      child: Container(
        width: double.infinity,
        height: 280, // Bumped from 250 to 280 to comfortably fit the legend
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(isIncrease, percentageChange),
            const SizedBox(height: 16),
            Expanded(
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: maxY,
                  barTouchData: _buildTouchData(),
                  titlesData: _buildTitles(daysForGraph, interval),
                  gridData: _buildGrid(interval),
                  borderData: _buildBorders(),
                  barGroups: _buildBarGroups(
                      daysForGraph, goodBeansColor, lowQualityBeansColor),
                ),
              ),
            ),

            const SizedBox(height: 5),

            // --- COLOR LABEL LEGEND ---
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildLegendItem('High Grade', goodBeansColor),
                const SizedBox(width: 24),
                _buildLegendItem('Low Grade', lowQualityBeansColor),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // --- Helper Methods ---

  Widget _buildHeader(bool isIncrease, double percentageChange) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text('sorting_stats_header'.tr(),
            style: const TextStyle(
                color: Color(0xFF737373),
                fontSize: 16,
                fontWeight: FontWeight.w500)),
        // Container(
        //   padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        //   decoration: BoxDecoration(
        //     color:
        //         isIncrease ? const Color(0xFFCAF4E4) : const Color(0xFFF4CACA),
        //     borderRadius: BorderRadius.circular(5),
        //   ),
        //   child: Row(
        //     children: [
        //       RotatedBox(
        //         quarterTurns: isIncrease ? 0 : 1,
        //         child: Icon(Icons.arrow_outward_sharp,
        //             color: isIncrease
        //                 ? const Color(0xFF19B27A)
        //                 : const Color(0xFFB21919),
        //             size: 17),
        //       ),
        //       const SizedBox(width: 2),
        //       Text("${percentageChange.abs().toStringAsFixed(1)}%",
        //           style: TextStyle(
        //               color: isIncrease
        //                   ? const Color(0xFF19B27A)
        //                   : const Color(0xFFB21919),
        //               fontSize: 13,
        //               fontWeight: FontWeight.bold)),
        //     ],
        //   ),
        // ),
      ],
    );
  }

  Widget _buildCompareGraph(
      BuildContext context, String monthA, String monthB) {
    // Aggregate totals per month
    double goodA = 0, lowA = 0, goodB = 0, lowB = 0;

    for (var s in sessions) {
      final sKey =
          "${s.timestamp.month.toString().padLeft(2, '0')}-${s.timestamp.year}";
      if (sKey == monthA) {
        goodA += s.currentGoodWeight.abs();
        lowA += s.currentLowWeight.abs();
      } else if (sKey == monthB) {
        goodB += s.currentGoodWeight.abs();
        lowB += s.currentLowWeight.abs();
      }
    }

    const Color goodColor = Color(0xFFD9A780);
    const Color lowColor = Color(0xFF573826);

    // Scale Y axis
    final double maxVal =
        [goodA, lowA, goodB, lowB].reduce((a, b) => a > b ? a : b);
    double maxY = (maxVal * 1.25).ceilToDouble();
    if (maxY < 10) maxY = 10;
    final double interval = maxY / 4;

    // Two bar groups: index 0 = Month A, index 1 = Month B
    final List<BarChartGroupData> barGroups = [
      BarChartGroupData(
        x: 0,
        barsSpace: 6,
        barRods: [
          BarChartRodData(
            toY: goodA,
            color: goodColor,
            width: 18,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(6),
              topRight: Radius.circular(6),
            ),
          ),
          BarChartRodData(
            toY: lowA,
            color: lowColor,
            width: 18,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(6),
              topRight: Radius.circular(6),
            ),
          ),
        ],
      ),
      BarChartGroupData(
        x: 1,
        barsSpace: 6,
        barRods: [
          BarChartRodData(
            toY: goodB,
            color: goodColor,
            width: 18,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(6),
              topRight: Radius.circular(6),
            ),
          ),
          BarChartRodData(
            toY: lowB,
            color: lowColor,
            width: 18,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(6),
              topRight: Radius.circular(6),
            ),
          ),
        ],
      ),
    ];

    return RepaintBoundary(
      child: Container(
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
            // Header
            Text(
              'comparison_graph_header'.tr(),
              style: const TextStyle(
                color: Color(0xFF737373),
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 16),

            // Chart
            Expanded(
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: maxY,
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => const Color(0xFF86543C),
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final label =
                            rodIndex == 0 ? 'High Grade' : 'Low Grade';
                        return BarTooltipItem(
                          '$label\n${_formatWeight(rod.toY)}',
                          const TextStyle(color: Colors.white, fontSize: 12),
                        );
                      },
                    ),
                  ),
                  titlesData: FlTitlesData(
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 32,
                        getTitlesWidget: (value, meta) {
                          final labels = [
                            monthA,
                            monthB
                          ]; // These are now "MM-YYYY"
                          final idx = value.toInt();
                          if (idx < 0 || idx >= labels.length)
                            return const SizedBox.shrink();

                          // Parse "MM-YYYY" into short display e.g. "May 26"
                          final parts = labels[idx].split('-');
                          final monthNum = int.tryParse(parts[0]) ?? 1;
                          final year =
                              parts.length > 1 ? parts[1].substring(2) : '';
                          const shortNames = [
                            'Jan',
                            'Feb',
                            'Mar',
                            'Apr',
                            'May',
                            'Jun',
                            'Jul',
                            'Aug',
                            'Sep',
                            'Oct',
                            'Nov',
                            'Dec'
                          ];
                          final shortLabel =
                              "${shortNames[monthNum - 1]} $year";

                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              shortLabel,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 40,
                        interval: interval,
                        getTitlesWidget: (value, meta) => value == 0
                            ? const SizedBox.shrink()
                            : Text(
                                _formatWeight(value),
                                style: const TextStyle(
                                    color: Colors.grey, fontSize: 9),
                              ),
                      ),
                    ),
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: interval,
                    getDrawingHorizontalLine: (value) =>
                        FlLine(color: Colors.grey[300], strokeWidth: 1),
                  ),
                  borderData: FlBorderData(
                    show: true,
                    border: Border(
                      left: BorderSide(color: Colors.grey[400]!),
                      bottom: BorderSide(color: Colors.grey[400]!, width: 1.5),
                      top: BorderSide(color: Colors.grey[200]!),
                    ),
                  ),
                  barGroups: barGroups,
                ),
              ),
            ),

            const SizedBox(height: 5),

            // Legend
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildLegendItem('High Grade', goodColor),
                const SizedBox(width: 24),
                _buildLegendItem('Low Grade', lowColor),
              ],
            ),
          ],
        ),
      ),
    );
  }

  BarTouchData _buildTouchData() {
    return BarTouchData(
      touchTooltipData: BarTouchTooltipData(
        getTooltipColor: (group) => const Color(0xFF86543C),
        getTooltipItem: (group, groupIndex, rod, rodIndex) {
          String label = rodIndex == 0 ? 'high_grade_label'.tr() : 'low_grade_label'.tr();
          return BarTooltipItem('$label: ${_formatWeight(rod.toY)}',
              const TextStyle(color: Colors.white));
        },
      ),
    );
  }

  FlTitlesData _buildTitles(List<DailySortingData> graphData, double interval) {
    return FlTitlesData(
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 30,
          getTitlesWidget: (value, meta) {
            final index = value.toInt();
            if (index >= 0 && index < graphData.length) {
              return Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: Text(DateFormat('MM/dd').format(graphData[index].date),
                    style: TextStyle(
                        color: index == graphData.length - 1
                            ? Colors.black
                            : Colors.grey,
                        fontSize: 10)),
              );
            }
            return const SizedBox.shrink();
          },
        ),
      ),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 40,
          interval: interval,
          getTitlesWidget: (value, meta) => value == 0
              ? const SizedBox.shrink()
              : Text(_formatWeight(value),
                  style: const TextStyle(color: Colors.grey, fontSize: 9)),
        ),
      ),
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    );
  }

  FlGridData _buildGrid(double interval) => FlGridData(
        show: true,
        drawVerticalLine: false,
        horizontalInterval: interval,
        getDrawingHorizontalLine: (value) =>
            FlLine(color: Colors.grey[300], strokeWidth: 1),
      );

  FlBorderData _buildBorders() => FlBorderData(
        show: true,
        border: Border(
          left: BorderSide(color: Colors.grey[400]!),
          bottom: BorderSide(color: Colors.grey[400]!, width: 1.5),
          top: BorderSide(color: Colors.grey[200]!),
        ),
      );

  List<BarChartGroupData> _buildBarGroups(
      List<DailySortingData> data, Color good, Color low) {
    return data.asMap().entries.map((entry) {
      return BarChartGroupData(
        x: entry.key,
        barRods: [
          BarChartRodData(
              toY: entry.value.totalGoodWeight,
              color: good,
              width: 12,
              borderRadius: _barRadius()),
          BarChartRodData(
              toY: entry.value.totalLowWeight,
              color: low,
              width: 12,
              borderRadius: _barRadius()),
        ],
      );
    }).toList();
  }

  BorderRadius _barRadius() => const BorderRadius.only(
      topLeft: Radius.circular(8), topRight: Radius.circular(8));

  // Legend Builder Helper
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
