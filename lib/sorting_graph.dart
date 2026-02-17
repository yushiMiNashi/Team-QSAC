import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'sorting_service.dart';
import 'package:easy_localization/easy_localization.dart';

class SortingGraphWidget extends StatelessWidget {
  final List<SortingSession> sessions;

  const SortingGraphWidget({super.key, required this.sessions});

  @override
  Widget build(BuildContext context) {
    // ---------------------------------------------------------
    // 1. DATA PREPARATION
    // ---------------------------------------------------------

    // Use ALL sessions (including running ones)
    final List<SortingSession> displaySessions = List.from(sessions);

    // Sort by Newest First (Index 0 = Newest)
    displaySessions.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    // --- Calculate Percentage Change ---
    double percentageChange = 0.0;
    bool isIncrease = true;

    if (displaySessions.length >= 2) {
      final currentSession = displaySessions[0];
      final previousSession = displaySessions[1];

      final double currentGood = currentSession.currentGoodCount.toDouble();
      final double previousGood = previousSession.currentGoodCount.toDouble();

      if (previousGood == 0) {
        percentageChange = currentGood > 0 ? 100.0 : 0.0;
      } else {
        percentageChange = ((currentGood - previousGood) / previousGood) * 100;
      }
      isIncrease = percentageChange >= 0;
    } else if (displaySessions.isNotEmpty) {
      isIncrease = true;
      percentageChange = 0.0;
    }

    // --- Prepare Graph Data (Top 6) ---
    List<SortingSession> sessionsForGraph;
    if (displaySessions.length > 6) {
      sessionsForGraph = displaySessions.sublist(0, 6);
    } else {
      sessionsForGraph = displaySessions;
    }

    // Reverse for Graph (Oldest -> Newest / Left -> Right)
    sessionsForGraph = sessionsForGraph.reversed.toList();

    // --- Calculate Dynamic Scales ---
    double maxDataValue = 0;
    for (var s in sessionsForGraph) {
      if (s.currentGoodCount > maxDataValue)
        maxDataValue = s.currentGoodCount.toDouble();
      if (s.currentLowCount > maxDataValue)
        maxDataValue = s.currentLowCount.toDouble();
    }

    // Add 20% headroom, ensure min height of 10
    double maxY = (maxDataValue * 1.2).ceilToDouble();
    if (maxY < 10) maxY = 10;

    // Interval Logic (~4 grid lines)
    double interval = maxY / 4;
    if (interval == 0) interval = 1;

    // --- Colors ---
    const Color goodBeansColor = Color(0xFFD9A780);
    const Color lowQualityBeansColor = Color(0xFF573826);

    // ---------------------------------------------------------
    // 2. UI BUILD
    // ---------------------------------------------------------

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
          // Header Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'sorting_stats_header'.tr(),
                style: const TextStyle(
                  color: Color(0xFF737373),
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (displaySessions.isNotEmpty)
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
                        "${percentageChange.abs().toStringAsFixed(1)}%",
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

          // Graph Widget
          Expanded(
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: maxY,
                minY: 0,

                // --- Tooltips ---
                barTouchData: BarTouchData(
                  enabled: true,
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (group) => const Color(0xFF86543C),
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      String label =
                          rodIndex == 0 ? 'good_label'.tr() : 'low_label'.tr();
                      return BarTooltipItem(
                        '$label: ${rod.toY.toInt()}',
                        const TextStyle(color: Colors.white),
                      );
                    },
                  ),
                ),

                // --- Titles (Axes) ---
                titlesData: FlTitlesData(
                  show: true,
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 30,
                      getTitlesWidget: (value, meta) {
                        final index = value.toInt();
                        if (index >= 0 && index < sessionsForGraph.length) {
                          final date = sessionsForGraph[index].timestamp;
                          final isLatest = index == sessionsForGraph.length - 1;
                          return Padding(
                            padding: const EdgeInsets.only(top: 8.0),
                            child: Text(
                              DateFormat('MM/dd').format(date),
                              style: TextStyle(
                                color: isLatest ? Colors.black : Colors.grey,
                                fontWeight: isLatest
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                fontSize: 10,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          );
                        }
                        return const Text('');
                      },
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 20,
                      interval: interval, // Use calculated interval
                      getTitlesWidget: (value, meta) {
                        if (value == 0) return const SizedBox.shrink();
                        return Text(
                          value.toInt().toString(),
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 9,
                          ),
                        );
                      },
                    ),
                  ),
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                ),

                // --- Grid Lines ---
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: interval, // Use calculated interval
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: Colors.grey[300],
                    strokeWidth: 1,
                  ),
                ),

                // --- Borders ---
                borderData: FlBorderData(
                  show: true,
                  border: Border(
                    left: BorderSide(color: Colors.grey[400]!),
                    top: BorderSide(color: Colors.grey[200]!),
                    right: const BorderSide(color: Colors.transparent),
                    bottom: BorderSide(color: Colors.grey[400]!, width: 1.5),
                  ),
                ),

                // --- Bar Data ---
                barGroups: sessionsForGraph.asMap().entries.map((entry) {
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
                          topLeft: Radius.circular(8),
                          topRight: Radius.circular(8),
                        ),
                      ),
                      BarChartRodData(
                        toY: session.currentLowCount.toDouble(),
                        color: lowQualityBeansColor,
                        width: 12,
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(8),
                          topRight: Radius.circular(8),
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
