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
    // 1. DATA PREPARATION (Only runs if sessions list changes)
    // ---------------------------------------------------------

    if (sessions.isEmpty) {
      return const SizedBox(
        height: 250,
        child: Center(child: Text("No data available")),
      );
    }

    final List<SortingSession> displaySessions = List.from(sessions);
    displaySessions.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    double percentageChange = 0.0;
    bool isIncrease = true;

    if (displaySessions.length >= 2) {
      final currentGood = displaySessions[0].currentGoodCount.toDouble();
      final previousGood = displaySessions[1].currentGoodCount.toDouble();
      percentageChange = previousGood == 0
          ? (currentGood > 0 ? 100.0 : 0.0)
          : ((currentGood - previousGood) / previousGood) * 100;
      isIncrease = percentageChange >= 0;
    }

    List<SortingSession> sessionsForGraph = displaySessions.length > 6
        ? displaySessions.sublist(0, 6).reversed.toList()
        : displaySessions.reversed.toList();

    double maxDataValue = 0;
    for (var s in sessionsForGraph) {
      if (s.currentGoodCount > maxDataValue)
        maxDataValue = s.currentGoodCount.toDouble();
      if (s.currentLowCount > maxDataValue)
        maxDataValue = s.currentLowCount.toDouble();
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
      // <--- THIS FIXES SCROLL LAG
      child: Container(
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
            _buildHeader(isIncrease, percentageChange),
            const SizedBox(height: 16),
            Expanded(
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: maxY,
                  barTouchData: _buildTouchData(),
                  titlesData: _buildTitles(sessionsForGraph, interval),
                  gridData: _buildGrid(interval),
                  borderData: _buildBorders(),
                  barGroups: _buildBarGroups(
                      sessionsForGraph, goodBeansColor, lowQualityBeansColor),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- Helper Methods to keep build() clean ---

  Widget _buildHeader(bool isIncrease, double percentageChange) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text('sorting_stats_header'.tr(),
            style: const TextStyle(
                color: Color(0xFF737373),
                fontSize: 16,
                fontWeight: FontWeight.w500)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color:
                isIncrease ? const Color(0xFFCAF4E4) : const Color(0xFFF4CACA),
            borderRadius: BorderRadius.circular(5),
          ),
          child: Row(
            children: [
              RotatedBox(
                quarterTurns: isIncrease ? 0 : 1,
                child: Icon(Icons.arrow_outward_sharp,
                    color: isIncrease
                        ? const Color(0xFF19B27A)
                        : const Color(0xFFB21919),
                    size: 17),
              ),
              const SizedBox(width: 2),
              Text("${percentageChange.abs().toStringAsFixed(1)}%",
                  style: TextStyle(
                      color: isIncrease
                          ? const Color(0xFF19B27A)
                          : const Color(0xFFB21919),
                      fontSize: 13,
                      fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ],
    );
  }

  BarTouchData _buildTouchData() {
    return BarTouchData(
      touchTooltipData: BarTouchTooltipData(
        getTooltipColor: (group) => const Color(0xFF86543C),
        getTooltipItem: (group, groupIndex, rod, rodIndex) {
          String label = rodIndex == 0 ? 'good_label'.tr() : 'low_label'.tr();
          return BarTooltipItem('$label: ${rod.toY.toInt()}',
              const TextStyle(color: Colors.white));
        },
      ),
    );
  }

  FlTitlesData _buildTitles(List<SortingSession> graphData, double interval) {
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
                child: Text(
                    DateFormat('MM/dd').format(graphData[index].timestamp),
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
          reservedSize: 20,
          interval: interval,
          getTitlesWidget: (value, meta) => value == 0
              ? const SizedBox.shrink()
              : Text(value.toInt().toString(),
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
      List<SortingSession> data, Color good, Color low) {
    return data.asMap().entries.map((entry) {
      return BarChartGroupData(
        x: entry.key,
        barRods: [
          BarChartRodData(
              toY: entry.value.currentGoodCount.toDouble(),
              color: good,
              width: 12,
              borderRadius: _barRadius()),
          BarChartRodData(
              toY: entry.value.currentLowCount.toDouble(),
              color: low,
              width: 12,
              borderRadius: _barRadius()),
        ],
      );
    }).toList();
  }

  BorderRadius _barRadius() => const BorderRadius.only(
      topLeft: Radius.circular(8), topRight: Radius.circular(8));
}
