import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:easy_localization/easy_localization.dart';
import 'sorting_service.dart';

class HomeSortingGraphWidget extends StatelessWidget {
  final List<SortingSession> sessions;

  const HomeSortingGraphWidget({
    super.key,
    required this.sessions,
  });

  @override
  Widget build(BuildContext context) {
    // ---------------------------------------------------------
    // 1. DATA PREPARATION
    // ---------------------------------------------------------

    // Sort by latest first
    final List<SortingSession> displaySessions = List.from(sessions);
    displaySessions.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    // Take only the latest 3 sessions
    List<SortingSession> sessionsForGraph = displaySessions.length > 3
        ? displaySessions.sublist(0, 3)
        : displaySessions;

    // Reverse so graph is Left -> Right (Oldest -> Newest)
    sessionsForGraph = sessionsForGraph.reversed.toList();

    final bool isEmpty = sessionsForGraph.isEmpty;

    // ---------------------------------------------------------
    // 2. SCALE CALCULATION
    // ---------------------------------------------------------

    double maxY = 10; // default height for empty graph

    if (!isEmpty) {
      for (var s in sessionsForGraph) {
        if (s.currentGoodCount > maxY) {
          maxY = s.currentGoodCount.toDouble();
        }
        if (s.currentLowCount > maxY) {
          maxY = s.currentLowCount.toDouble();
        }
      }
      maxY = (maxY * 1.2).ceilToDouble();
      if (maxY < 10) maxY = 10;
    }

    // ---------------------------------------------------------
    // 3. COLORS
    // ---------------------------------------------------------

    const Color goodBeansColor = Color(0xFFD9A780);
    const Color lowQualityBeansColor = Color(0xFF573826);

    // ---------------------------------------------------------
    // 4. UI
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
          Text(
            'sorting_stats_header'.tr(),
            maxLines: 2,
            overflow: TextOverflow.visible,
            style: const TextStyle(
              color: Color(0xFF737373),
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),

          const SizedBox(height: 10),

          // Graph
          Expanded(
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                minY: 0,
                maxY: maxY,

                // --- Tooltip ---
                barTouchData: BarTouchData(
                  enabled: !isEmpty,
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => const Color(0xFF86543C),
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final label =
                          rodIndex == 0 ? 'good_label'.tr() : 'low_label'.tr();
                      return BarTooltipItem(
                        '$label: ${rod.toY.toInt()}',
                        const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      );
                    },
                  ),
                ),

                // --- Titles ---
                titlesData: FlTitlesData(
                  show: true,
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: !isEmpty,
                      reservedSize: 22,
                      getTitlesWidget: (value, meta) {
                        if (isEmpty) return const SizedBox.shrink();
                        final index = value.toInt();
                        if (index >= 0 && index < sessionsForGraph.length) {
                          final date = sessionsForGraph[index].timestamp;
                          final isLatest = index == sessionsForGraph.length - 1;
                          return Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              DateFormat('MM/dd').format(date),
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
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                ),

                // --- Grid ---
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: maxY / 4,
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: Colors.grey[300],
                    strokeWidth: 1,
                  ),
                ),

                // --- Border ---
                borderData: FlBorderData(
                  show: true,
                  border: Border(
                    bottom: BorderSide(color: Colors.grey[400]!, width: 1),
                  ),
                ),

                // --- Bars ---
                barGroups: isEmpty
                    ? []
                    : sessionsForGraph.asMap().entries.map((entry) {
                        final index = entry.key;
                        final session = entry.value;
                        return BarChartGroupData(
                          x: index,
                          barRods: [
                            BarChartRodData(
                              toY: session.currentGoodCount.toDouble(),
                              color: goodBeansColor,
                              width: 12,
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(4),
                                topRight: Radius.circular(4),
                              ),
                            ),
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
