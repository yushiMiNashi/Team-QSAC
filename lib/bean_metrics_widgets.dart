import 'package:flutter/material.dart';

class BeanMetricsSection extends StatelessWidget {
  final String goodWeight;
  final String badWeight;
  final String? goodHistoryValue; // Changed to optional
  final String? badHistoryValue; // Changed to optional
  final String? goodHistoryDesc; // Changed to optional
  final String? badHistoryDesc; // Changed to optional

  const BeanMetricsSection({
    super.key,
    required this.goodWeight,
    required this.badWeight,
    this.goodHistoryValue, // Removed default empty strings
    this.badHistoryValue,
    this.goodHistoryDesc,
    this.badHistoryDesc,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 0),
      child: Row(
        children: [
          Expanded(
            child: _MetricCard(
              title: "High Grade",
              valueText: goodWeight,
              unitText: "kg",
              historyValue: goodHistoryValue,
              historyDescription: goodHistoryDesc,
              historyValueColor: Colors.green,
              accentColor: const Color(0xFFC19A6B),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _MetricCard(
              title: "Low Grade",
              valueText: badWeight,
              unitText: "kg",
              historyValue: badHistoryValue,
              historyDescription: badHistoryDesc,
              historyValueColor: Colors.blue,
              accentColor: const Color(0xFF4B2E1D),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String title;
  final String valueText;
  final String unitText;
  final String? historyValue;
  final String? historyDescription;
  final Color historyValueColor;
  final Color accentColor;

  const _MetricCard({
    required this.title,
    required this.valueText,
    required this.unitText,
    this.historyValue,
    this.historyDescription,
    required this.historyValueColor,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final bool hasHistory = historyValue != null && historyValue!.isNotEmpty;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.05),
            spreadRadius: 1,
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            // ✨ FIX 1: Wrap in IntrinsicHeight so children can match heights perfectly
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Container(
                    width: 4,
                    height: double
                        .infinity, // ✨ FIX 2: Changed from 35 to double.infinity
                    decoration: BoxDecoration(
                      color: accentColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey[500],
                          ),
                        ),
                        const SizedBox(height: 2),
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
          ),
          if (hasHistory) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(left: 16),
              child: RichText(
                text: TextSpan(
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w500),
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
        ],
      ),
    );
  }
}
