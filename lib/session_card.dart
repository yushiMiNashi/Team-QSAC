import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:intl/intl.dart';
import 'package:easy_localization/easy_localization.dart';
import 'sorting_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SessionCard extends StatelessWidget {
  final SortingSession session;
  final VoidCallback? onDelete;

  const SessionCard({
    super.key,
    required this.session,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {

    final displayGoodCount = session.currentGoodCount.abs();
    final displayLowCount = session.currentLowCount.abs();
    final displayGoodWeight = session.currentGoodWeight.abs();
    final displayLowWeight = session.currentLowWeight.abs();
    final displayTotalValue = session.estimatedTotalValue.abs();
    final displayTotalCount =
        (session.currentGoodCount + session.currentLowCount).abs();

    final formattedTimestamp =
        DateFormat('MM/dd/yyyy • h:mm a').format(session.timestamp.toLocal());
    final formattedSales = NumberFormat.currency(
      locale: 'en_PH',
      symbol: '₱',
      decimalDigits: 2,
    ).format(displayTotalValue);

    // Style constants
    const primaryColor = Color(0xFF573826); // Deep Cacao Brown
    const goodBeanColor = Color(0xFFD9A780); // Light Cacao
    const lowBeanColor = Color(0xFF573826); // Dark Cacao (Same as primary)

    Widget innerCard = Container(
      width: double.infinity,
      // ADD THIS LINE TO FIX THE LEAKING COLORS
      clipBehavior: Clip.antiAlias,

      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            // 1. Status Accent Bar
            // (Now it will be automatically rounded on the left because of Clip.antiAlias)
            

            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 2. Header: Date & Process Indicator
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          formattedTimestamp,
                          style: TextStyle(
                              color: Colors.grey.shade500,
                              fontSize: 12, // Slightly increased
                              fontWeight: FontWeight.w500),
                        ),
                        if (session.isInProcess) const BlinkingText(),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // 3. Main Stats: Total Count
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '$displayTotalCount',
                          style: const TextStyle(
                              fontSize: 28, // Increased for impact
                              fontWeight: FontWeight.bold,
                              color: primaryColor),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'beans_sorted_suffix'.tr().toUpperCase(),
                          style: TextStyle(
                              fontSize: 11, // Slightly increased
                              letterSpacing: 0.5,
                              color: Colors.grey.shade400,
                              fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16), // More breathing room

                    // 4. Detailed Breakdown (Using custom solid circles)
                    Row(
                      children: [
                        Expanded(
                          child: _buildStyledStat(
                            goodBeanColor,
                            'good_label'.tr(),
                            displayGoodCount,
                            displayGoodWeight,
                          ),
                        ),
                        Expanded(
                          child: _buildStyledStat(
                            lowBeanColor,
                            'low_label'.tr(),
                            displayLowCount,
                            displayLowWeight,
                          ),
                        ),
                      ],
                    ),

                    // 5. Footer: Estimated Value
                    if (!session.isInProcess) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10), // Increased padding
                        decoration: BoxDecoration(
                          color: const Color(0xFFFBF9F7),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('estimated_sales'.tr(),
                                style: const TextStyle(
                                    fontSize: 13,
                                    color: Colors.black54,
                                    fontWeight: FontWeight.w500)),
                            Text(formattedSales,
                                style: const TextStyle(
                                    fontSize: 17, // Increased size
                                    color: primaryColor,
                                    fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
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
                    // 2. SET RADIUS TO ZERO
                    // The outer 'innerCard' clipBehavior will handle the rounding
                    borderRadius: BorderRadius.zero,
                  ),
                ],
              ),
              child: innerCard,
            )
          : innerCard,
    );
  }

  Widget _buildStyledStat(
      Color circleColor, String label, int count, double weight) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // 1. Solid Color Circle
        Container(
          width: 14, // Balanced size
          height: 14,
          decoration: BoxDecoration(
            color: circleColor,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.black.withOpacity(0.05), width: 1),
          ),
        ),
        const SizedBox(width: 10),

        // 2. Stats Column
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                count.toString(),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 19, // Larger count for field visibility
                  color: Color(0xFF333333),
                  height: 1.1,
                ),
              ),
              Text(
                '${weight.toStringAsFixed(1)}g $label',
                style: TextStyle(
                  fontSize: 13, // Larger subtext
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------
// 3. ANIMATION COMPONENT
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
        'in_process'.tr(),
        style: const TextStyle(
          color: Colors.grey,
          fontStyle: FontStyle.italic,
        ),
      ),
    );
  }
}
