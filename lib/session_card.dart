import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:intl/intl.dart';
import 'package:easy_localization/easy_localization.dart';
import 'sorting_service.dart';
import 'session_detail_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
        DateFormat('MM/dd/yyyy • h:mm a').format(session.timestamp.toLocal());


    // 1. Calculate actual weight in kg
    final double estimatedSales = session.estimatedTotalValue;

    final String formattedSales = NumberFormat.currency(
      locale: 'en_PH',
      symbol: '₱',
      decimalDigits: 2,
    ).format(estimatedSales);

    // --- Inner Card Layout ---
    Widget innerCard = GestureDetector(
      onTap: () {
        // This will open your new gallery page
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => SessionDetailPage(session: session),
          ),
        );
      },
      child: Container(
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
                // Left Side: Text Details (Expanded to take up available space)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Total Beans Sorted (Protected with ellipsis)

                      
                      Text(
                        '${session.currentGoodCount + session.currentLowCount} ${'beans_sorted_suffix'.tr()}',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w400,
                          color: Colors.black87,
                        ),
                        overflow:
                            TextOverflow.ellipsis, // Crucial for long strings
                        maxLines: 1, // Crucial for long strings
                      ),
                      const SizedBox(height: 4),

                      // Good Count Row (Now using the revised, flexible _buildCountRow)
                      _buildCountRow(
                        count: session.currentGoodCount,
                        label: 'good_label'.tr(),
                        weight: session.currentGoodWeight,
                      ),

                      // Low Count Row
                      _buildCountRow(
                        count: session.currentLowCount,
                        label: 'low_label'.tr(),
                        weight: session.currentLowWeight,
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 5),

                // Right Side: Image Placeholders (Fixed width, which is fine)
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

  // ---------------------------------------------------------
// 2. HELPER WIDGETS (REVISED)
// ---------------------------------------------------------

  Widget _buildCountRow({
    required int count,
    required String label,
    required double weight,
  }) {
    return Row(
      // Use MainAxisAlignment.start to align the row elements
      mainAxisAlignment: MainAxisAlignment.start,
      children: [
        // 1. Count (Small, fixed width to keep numbers aligned)
        SizedBox(
          width: 30, // Keep this small fixed width for number alignment
          child: Text(
            count.toString(),
            style: const TextStyle(fontSize: 15, color: Colors.black54),
          ),
        ),
        const SizedBox(width: 4), // Small gap

        // 2. Label (Flexible space for the label)
        Expanded(
          // Allow the label to take up most of the remaining space
          child: Text(
            label,
            style: const TextStyle(fontSize: 15, color: Colors.black54),
            overflow: TextOverflow.ellipsis, // Add ellipsis for safety
            maxLines: 1,
          ),
        ),
        const SizedBox(width: 4), // Small gap

        // 3. Weight (Aligned to the end of the row)
        Text(
          '- ${weight.toStringAsFixed(1)} g',
          style: const TextStyle(fontSize: 15, color: Colors.black54),
        ),
      ],
    );
  }

  Widget _buildImagePlaceholder({required int count, required bool isGood}) {
    final String type = isGood ? 'good' : 'bad';

    String finalFileName =
        (session.filename != null && session.filename!.isNotEmpty)
            ? "${session.filename}_$type.jpg"
            : "${session.id}_$type.jpg";

    // --- CACHE BUSTING MAGIC ---
    // We add ?v= plus the current count. This makes the URL unique
    // every time a new bean is detected, forcing the UI to refresh.
    final String imageUrl = Supabase.instance.client.storage
            .from('images')
            .getPublicUrl(finalFileName) +
        "?v=$count";

    return Container(
      width: 70,
      height: 70,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
        color: isGood ? const Color(0xFFC7A185) : const Color(0xFF5A3E30),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Stack(
          children: [
            // Using a unique Key here also helps Flutter distinguish the updates
            Image.network(
              imageUrl,
              key: ValueKey(imageUrl), // Force widget rebuild when URL changes
              fit: BoxFit.cover,
              width: 70,
              height: 70,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return const Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(Color(0xFF3f2e26)),
                    ),
                  ),
                );
              },
              errorBuilder: (context, error, stackTrace) {
                // If no bean has been found for this side yet, show nothing
                return Container();
              },
            ),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black26,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  count > 99 ? '99+' : count.toString(),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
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
