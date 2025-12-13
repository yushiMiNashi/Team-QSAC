import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:intl/intl.dart';
import 'package:easy_localization/easy_localization.dart';
import 'sorting_service.dart';

class SessionCard extends StatelessWidget {
  final SortingSession session;
  final VoidCallback? onDelete; // If null, slide-to-delete is disabled

  const SessionCard({
    super.key,
    required this.session,
    this.onDelete,
  });

  // ---------------------------------------------------------
  // 1. UI BUILD
  // ---------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    // --- Data Preparation ---
    final formattedTimestamp =
        DateFormat('MM/dd/yyyy • h:mm a').format(session.timestamp);

    final double marketPrice = session.marketPriceAtTimeOfSorting;
    final double goodWeightKg = session.targetGoodWeight / 1000.0;
    final double estimatedSales = goodWeightKg * marketPrice;
    final String formattedSales = NumberFormat.currency(
      locale: 'en_PH',
      symbol: '₱',
      decimalDigits: 2,
    ).format(estimatedSales);

    // --- Inner Card Layout ---
    Widget innerCard = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Timestamp Header
          Text(
            formattedTimestamp,
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 12,
              fontWeight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: 8),

          // Main Stats Row
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Left Side: Text Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${session.currentGoodCount + session.currentLowCount} ${'beans_sorted_suffix'.tr()}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w400,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 4),
                    _buildCountRow(
                      count: session.currentGoodCount,
                      label: 'good_label'.tr(),
                      weight: session.currentGoodWeight,
                    ),
                    _buildCountRow(
                      count: session.currentLowCount,
                      label: 'low_label'.tr(),
                      weight: session.currentLowWeight,
                    ),
                  ],
                ),
              ),
              // Right Side: Image Placeholders
              Row(
                children: [
                  _buildImagePlaceholder(
                    count: session.currentGoodCount,
                    isGood: true,
                  ),
                  const SizedBox(width: 8),
                  _buildImagePlaceholder(
                    count: session.currentLowCount,
                    isGood: false,
                  ),
                ],
              ),
            ],
          ),

          // Footer: Estimated Sales (Only if finished)
          if (!session.isInProcess)
            Column(
              children: [
                const Divider(
                    height: 20, thickness: 1, color: Color(0xFFe9e7e8)),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'estimated_sales'.tr(),
                      style: const TextStyle(
                        fontSize: 15,
                        color: Colors.black54,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    Text(
                      formattedSales,
                      style: const TextStyle(
                        fontSize: 16,
                        color: Color.fromARGB(255, 79, 79, 79),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );

    // --- Blinking "In Process" Indicator ---
    Widget blinkingOutside = session.isInProcess
        ? const Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: EdgeInsets.only(top: 6, right: 4),
              child: BlinkingText(),
            ),
          )
        : const SizedBox.shrink();

    Widget cardWithProcessText = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        innerCard,
        blinkingOutside,
      ],
    );

    // --- Slide to Delete Logic ---
    if (onDelete != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10.0),
        child: Slidable(
          key: ValueKey(session.id),
          endActionPane: ActionPane(
            motion: const StretchMotion(),
            extentRatio: 0.2,
            children: [
              SlidableAction(
                onPressed: (context) => onDelete!(),
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                icon: Icons.delete,
                borderRadius: BorderRadius.circular(8),
              ),
            ],
          ),
          child: cardWithProcessText,
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10.0),
      child: cardWithProcessText,
    );
  }

  // ---------------------------------------------------------
  // 2. HELPER WIDGETS
  // ---------------------------------------------------------

  Widget _buildCountRow({
    required int count,
    required String label,
    required double weight,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 30,
          child: Text(
            count.toString(),
            style: const TextStyle(fontSize: 15, color: Colors.black54),
          ),
        ),
        SizedBox(
          width: 75,
          child: Text(
            label,
            style: const TextStyle(fontSize: 15, color: Colors.black54),
          ),
        ),
        Text(
          '- ${weight.toStringAsFixed(1)} g',
          style: const TextStyle(fontSize: 15, color: Colors.black54),
        ),
      ],
    );
  }

  Widget _buildImagePlaceholder({required int count, required bool isGood}) {
    final Color boxColor =
        isGood ? const Color(0xFFC7A185) : const Color(0xFF5A3E30);

    String displayCount = count.toString();
    if (count > 99) {
      displayCount = '99+';
    }

    return Container(
      width: 70,
      height: 70,
      decoration: BoxDecoration(
        color: boxColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Center(
        child: Text(
          displayCount,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: Colors.white,
            shadows: [
              Shadow(
                blurRadius: 2.0,
                color: Colors.black.withOpacity(0.5),
                offset: const Offset(1, 1),
              ),
            ],
          ),
        ),
      ),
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
