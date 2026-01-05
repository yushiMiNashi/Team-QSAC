import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'sorting_service.dart';
import 'package:easy_localization/easy_localization.dart';

class HomeSortingGraphWidget extends StatelessWidget {
  final List<SortingSession> sessions;

  const HomeSortingGraphWidget({super.key, required this.sessions});

  @override
  Widget build(BuildContext context) {
    // ---------------------------------------------------------
    // 1. DATA PREPARATION
    // ---------------------------------------------------------

    // Sort by latest first
    final List<SortingSession> displaySessions = List.from(sessions);
    displaySessions.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    // Get only the top 3 latest sessions
    List<SortingSession> sessionsForGraph;
    if (displaySessions.length > 3) {
      sessionsForGraph = displaySessions.sublist(0, 3);
    } else {
      sessionsForGraph = displaySessions;
    }

    // Reverse again so they appear chronologically (Left -> Right)
    sessionsForGraph = sessionsForGraph.reversed.toList();

    // Handle Empty State
    if (sessionsForGraph.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.center,
        child: Text(
          "no_data".tr(),
          textAlign: TextAlign.center, // <--- Fix 1: Center text if it wraps
          style: const TextStyle(color: Colors.grey, fontSize: 14),
        ),
      );
    }

    // Calculate Dynamic Max Y (Chart Height)
    double maxY = 0;
    for (var s in sessionsForGraph) {
      if (s.currentGoodCount > maxY) maxY = s.currentGoodCount.toDouble();
      if (s.currentLowCount > maxY) maxY = s.currentLowCount.toDouble();
    }
    maxY = (maxY * 1.2).ceilToDouble(); // Add 20% buffer space
    if (maxY < 10) maxY = 10; // Minimum height

    // Define Colors
    const Color goodBeansColor = Color(0xFFD9A780);
    const Color lowQualityBeansColor = Color(0xFF573826);

    // ---------------------------------------------------------
    // 2. UI BUILD
    // ---------------------------------------------------------
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'sorting_stats_header'.tr(),
                  style: const TextStyle(
                    color: Color(0xFF737373),
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                  // <--- Fix 2: Allow text to wrap to 2 lines instead of cutting off
                  maxLines: 2,
                  overflow: TextOverflow.visible,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Graph
          Expanded(
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: maxY,
                minY: 0,
                // --- Tooltip Configuration ---
                barTouchData: BarTouchData(
                  enabled: true,
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (group) => const Color(0xFF86543C),
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      String label =
                          rodIndex == 0 ? 'good_label'.tr() : 'low_label'.tr();
                      return BarTooltipItem(
                        '$label: ${rod.toY.toInt()}',
                        const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      );
                    },
                  ),
                ),
                // --- Axis Titles ---
                titlesData: FlTitlesData(
                  show: true,
                  // Bottom Dates
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize:
                          22, // <--- Fix 3: Increased space slightly for text
                      getTitlesWidget: (value, meta) {
                        final index = value.toInt();
                        if (index >= 0 && index < sessionsForGraph.length) {
                          final date = sessionsForGraph[index].timestamp;
                          final isLatest = index == sessionsForGraph.length - 1;
                          return Padding(
                            padding: const EdgeInsets.only(top: 4.0),
                            child: Text(
                              DateFormat('MM/dd').format(date),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: isLatest ? Colors.black : Colors.grey,
                                fontWeight: isLatest
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                fontSize: 9,
                              ),
                            ),
                          );
                        }
                        return const Text('');
                      },
                    ),
                  ),
                  // Hide other axes
                  leftTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                ),
                // --- Grid Lines ---
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: maxY / 4,
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: Colors.grey[300],
                    strokeWidth: 1,
                  ),
                ),
                // --- Borders ---
                borderData: FlBorderData(
                  show: true,
                  border: Border(
                    bottom: BorderSide(color: Colors.grey[400]!, width: 1),
                  ),
                ),
                // --- Bar Data ---
                barGroups: sessionsForGraph.asMap().entries.map((entry) {
                  final index = entry.key;
                  final session = entry.value;
                  return BarChartGroupData(
                    x: index,
                    barRods: [
                      // Rod 1: Good Beans
                      BarChartRodData(
                        toY: session.currentGoodCount.toDouble(),
                        color: goodBeansColor,
                        width: 12,
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(4),
                          topRight: Radius.circular(4),
                        ),
                      ),
                      // Rod 2: Low Quality Beans
                      BarChartRodData(
                        toY: session.currentLowCount.toDouble(),
                        color: lowQualityBeansColor,
                        width: 12,
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(4),
                          topRight: Radius.circular(4),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
