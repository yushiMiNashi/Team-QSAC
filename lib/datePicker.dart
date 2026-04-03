import 'package:flutter/material.dart';

class CustomDateRangePicker {
  static Future<DateTimeRange?> show({
    required BuildContext context,
    DateTimeRange? initialRange,
  }) async {
    final DateTime today = DateTime.now();

    return await showDialog<DateTimeRange>(
      context: context,
      builder: (BuildContext context) {
        DateTime? startDate = initialRange?.start;
        DateTime? endDate = initialRange?.end;

        DateTime currentMonth = DateTime(today.year, today.month);
        bool showYearPicker = false;

        return StatefulBuilder(
          builder: (context, setState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 450),
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      /// HEADER
                      Container(
                        decoration: const BoxDecoration(
                          color: Color(0xFF6B3F2B),
                          borderRadius:
                              BorderRadius.vertical(top: Radius.circular(18)),
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 8),
                        child: Row(
                          children: [
                            IconButton(
                              icon:
                                  const Icon(Icons.close, color: Colors.white),
                              onPressed: () => Navigator.pop(context),
                            ),
                            const Expanded(
                              child: Text(
                                "Select Date",
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 18,
                                ),
                              ),
                            ),
                            const SizedBox(width: 48),
                          ],
                        ),
                      ),

                      const SizedBox(height: 5),

                      /// FROM - TO
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _dateTile("From", startDate),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12),
                            child: Icon(Icons.arrow_right_alt),
                          ),
                          _dateTile("To", endDate),
                        ],
                      ),

                      const SizedBox(height: 5),
                      const Divider(),

                      /// MONTH + YEAR HEADER
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.chevron_left),
                              onPressed: () {
                                setState(() {
                                  currentMonth = DateTime(currentMonth.year,
                                      currentMonth.month - 1);
                                });
                              },
                            ),
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  showYearPicker = !showYearPicker;
                                });
                              },
                              child: Column(
                                children: [
                                  Text(
                                    "${currentMonth.month}/${currentMonth.year}",
                                    style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold),
                                  ),
                                  const Icon(Icons.arrow_drop_down, size: 18),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.chevron_right),
                              onPressed: () {
                                final nextMonth = DateTime(
                                    currentMonth.year, currentMonth.month + 1);

                                if (nextMonth.isAfter(today)) return;

                                setState(() {
                                  currentMonth = nextMonth;
                                });
                              },
                            ),
                          ],
                        ),
                      ),

                      /// WEEK LABELS
                      if (!showYearPicker)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              Text("S"),
                              Text("M"),
                              Text("T"),
                              Text("W"),
                              Text("T"),
                              Text("F"),
                              Text("S"),
                            ],
                          ),
                        ),

                      /// MAIN CONTENT
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: showYearPicker
                            ? _buildYearPicker(
                                currentMonth,
                                (selectedYear) {
                                  setState(() {
                                    currentMonth = DateTime(
                                        selectedYear, currentMonth.month);
                                    showYearPicker = false;
                                  });
                                },
                              )
                            : _buildCalendar(
                                currentMonth,
                                startDate,
                                endDate,
                                (date) {
                                  if (date.isAfter(today)) return;

                                  setState(() {
                                    if (startDate == null ||
                                        (startDate != null &&
                                            endDate != null)) {
                                      startDate = date;
                                      endDate = null;
                                    } else {
                                      if (date.isBefore(startDate!)) {
                                        startDate = date;
                                      } else {
                                        endDate = date;
                                      }
                                    }
                                  });
                                },
                              ),
                      ),

                      /// BUTTONS
                      SafeArea(
                        top: false,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              OutlinedButton(
                                onPressed: () {
                                  setState(() {
                                    startDate = null;
                                    endDate = null;
                                  });
                                },
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF6B3F2B),
                                  side: const BorderSide(
                                      color: Color(0xFFD2A679)),
                                  shape: const StadiumBorder(),
                                ),
                                child: const Text("Reset"),
                              ),
                              const Spacer(),
                              ElevatedButton(
                                onPressed:
                                    (startDate != null && endDate != null)
                                        ? () => Navigator.pop(
                                              context,
                                              DateTimeRange(
                                                  start: startDate!,
                                                  end: endDate!),
                                            )
                                        : null,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFD2A679),
                                  foregroundColor: Colors.white,
                                  shape: const StadiumBorder(),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 32, vertical: 12),
                                ),
                                child: const Text("Apply"),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// CALENDAR
  static Widget _buildCalendar(DateTime month, DateTime? startDate,
      DateTime? endDate, Function(DateTime) onTap) {
    final today = DateTime.now();
    final firstDay = DateTime(month.year, month.month, 1);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;

    int startWeekday = firstDay.weekday % 7;

    List<Widget> cells = [];

    for (int i = 0; i < startWeekday; i++) {
      cells.add(const SizedBox());
    }

    for (int i = 1; i <= daysInMonth; i++) {
      final date = DateTime(month.year, month.month, i);

      bool isStart = _isSameDay(date, startDate);
      bool isEnd = _isSameDay(date, endDate);
      bool isFuture = date.isAfter(today);

      bool isInRange = startDate != null &&
          endDate != null &&
          date.isAfter(startDate) &&
          date.isBefore(endDate);

      cells.add(
        GestureDetector(
          onTap: () => onTap(date),
          child: Container(
            margin: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: isFuture
                  ? Colors.transparent
                  : isStart || isEnd
                      ? const Color(0xFF6B3F2B)
                      : isInRange
                          ? const Color(0xFF6B3F2B).withOpacity(0.2)
                          : Colors.transparent,
              borderRadius: BorderRadius.horizontal(
                left: isStart ? const Radius.circular(20) : Radius.zero,
                right: isEnd ? const Radius.circular(20) : Radius.zero,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              "$i",
              style: TextStyle(
                color: isFuture
                    ? Colors.grey
                    : isStart || isEnd
                        ? Colors.white
                        : Colors.black,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      );
    }

    return GridView.count(
      shrinkWrap: true,
      crossAxisCount: 7,
      childAspectRatio: 1.1,
      physics: const NeverScrollableScrollPhysics(),
      children: cells,
    );
  }

  /// YEAR PICKER (RESPONSIVE GRID)
  static Widget _buildYearPicker(
      DateTime currentMonth, Function(int) onYearSelected) {
    final int currentYear = DateTime.now().year;

    return LayoutBuilder(
      builder: (context, constraints) {
        int crossAxisCount = constraints.maxWidth > 350 ? 3 : 2;

        return GridView.builder(
          shrinkWrap: true,
          padding: const EdgeInsets.all(12),
          itemCount: currentYear - 2019,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.2,
          ),
          itemBuilder: (context, index) {
            final year = 2020 + index;
            final isSelected = year == currentMonth.year;

            return GestureDetector(
              onTap: () => onYearSelected(year),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color:
                      isSelected ? const Color(0xFF6B3F2B) : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF6B3F2B)),
                ),
                child: Text(
                  "$year",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isSelected ? Colors.white : const Color(0xFF6B3F2B),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  static bool _isSameDay(DateTime a, DateTime? b) {
    return b != null &&
        a.year == b.year &&
        a.month == b.month &&
        a.day == b.day;
  }

  static Widget _dateTile(String label, DateTime? date) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 12)),
        Text(
          date != null
              ? "${date.month}/${date.day}/${date.year}"
              : "mm/dd/yyyy",
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}
