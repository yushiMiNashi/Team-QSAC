import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:intl/intl.dart';
import 'package:easy_localization/easy_localization.dart';
import 'sorting_service.dart';

class SessionCard extends StatelessWidget {
  final SortingSession session;
  final VoidCallback? onDelete;
   final String? highlight;

  const SessionCard({
    super.key,
    required this.session,
    this.onDelete,
    this.highlight,
  });

  // Dynamic threshold formatting: Under 1000 grams -> 'g', Over/Equal 1000 grams -> 'kg'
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

  @override
  Widget build(BuildContext context) {
    final displayGoodCount = session.currentGoodCount.abs();
    final displayLowCount = session.currentLowCount.abs();
    final displayGoodWeight = session.currentGoodWeight.abs();
    final displayLowWeight = session.currentLowWeight.abs();

    final bool showGoodOnly = highlight == "good";
    final bool showLowOnly = highlight == "low";

    // Total aggregate header values
    final displayTotalCount =
        (session.currentGoodCount + session.currentLowCount).abs();
    final double totalWeightGrams = displayGoodWeight + displayLowWeight;

    // 2. FIXED LOGIC: Base individual estimations directly on their own weights (Converted grams to kg)
    final double calculatedGoodValue =
        (displayGoodWeight / 1000.0) * session.priceGoodAtSession;
    final double calculatedBadValue =
        (displayLowWeight / 1000.0) * session.priceBadAtSession;

    // 3. Formatter Rules
    final formattedTimestamp =
        DateFormat('MM/dd/yyyy • h:mm a').format(session.timestamp.toLocal());
    final priceFormatter = NumberFormat('#,##0', 'en_PH');

    final formattedGoodPrice = priceFormatter.format(calculatedGoodValue);
    final formattedBadPrice = priceFormatter.format(calculatedBadValue);

    const textDarkColor = Color(0xFF1A1A1A);
    const textMutedColor = Color(0xFF9E9E9E);
    const goodColor = Color(0xFFD9A780);
    const badColor = Color(0xFF5A3E2B);

    

    Widget innerCard = Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // 1. Header Row: Timestamp + Live Blinking State Status
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  formattedTimestamp,
                  style: const TextStyle(
                    color: textMutedColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                  ),
                ),
                // Listens directly to the service's realtime status flag!
                if (session.isInProcess) const BlinkingText(),
              ],
            ),
            const SizedBox(height: 5),

            Divider(
              color: Colors.grey.withOpacity(0.2),
              thickness: 1.3,
              height: 1,
            ),
            const SizedBox(height: 10),

            // 2. Title Section
            Row(
              children: [
                Text(
                  _formatDynamicWeight(totalWeightGrams),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: textDarkColor,
                  ),
                ),
                const SizedBox(width: 6),
                const Text(
                  'Bean Sorted',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: textDarkColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // 3. GOOD BEAN ROW BLOCK
            if (!showLowOnly) ...[
              _buildQualityRow(
                color: goodColor,
                label: 'High Grade',
                weightText: _formatDynamicWeight(session.currentGoodWeight),
                estimatedPrice: formattedGoodPrice,
                textColor: textDarkColor,
                mutedColor: textMutedColor,
                showPrice: !session.isInProcess,
              ),
              const SizedBox(height: 10),
            ],

            // 4. BAD BEAN ROW BLOCK
            if (!showGoodOnly)
              _buildQualityRow(
                color: badColor,
                label: 'Low Grade',
                weightText: _formatDynamicWeight(session.currentLowWeight),
                estimatedPrice: formattedBadPrice,
                textColor: textDarkColor,
                mutedColor: textMutedColor,
                showPrice: !session.isInProcess,
              ),
          ],
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 14.0),
      child: onDelete != null
          ? Slidable(
              key: ValueKey(session.id),
              endActionPane: ActionPane(
                motion: const StretchMotion(),
                extentRatio: 0.25,
                children: [
                  SlidableAction(
                    onPressed: (context) => onDelete!(),
                    backgroundColor: Colors.red.shade400,
                    foregroundColor: Colors.white,
                    icon: Icons.delete_outline_rounded,
                    borderRadius: BorderRadius.zero,
                  ),
                ],
              ),
              child: innerCard,
            )
          : innerCard,
    );
  }

  Widget _buildQualityRow({
    required Color color,
    required String label,
    required String weightText,
    required String estimatedPrice,
    required Color textColor,
    required Color mutedColor,
    required bool showPrice,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8F9FA),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  color: mutedColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              Text(
                weightText,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
            ],
          ),
        ),
        if (showPrice) ...[
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Estimated Price:',
                  style: TextStyle(
                    fontSize: 15,
                    color: mutedColor,
                  ),
                ),
                Text(
                  '$estimatedPrice PHP',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------
// BLINKING SYSTEM COMPONENT
// ---------------------------------------------------------
class BlinkingText extends StatefulWidget {
  const BlinkingText({super.key});

  @override
  State<BlinkingText> createState() => _BlinkingTextState();
}

class _BlinkingTextState extends State<BlinkingText>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _controller,
      child: Text(
        'in_process'.tr(), // Renders your localized "sorting..." text cleanly
        style: const TextStyle(
          color: Colors
              .orange, // Made slightly distinct so users track active streams easily
          fontStyle: FontStyle.italic,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
