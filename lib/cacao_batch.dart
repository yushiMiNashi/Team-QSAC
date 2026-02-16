// lib/models/cacao_batch.dart

class CacaoBatch {
  final String id;
  final String status; // 'sorting' or 'completed'
  final double weightGood;
  final double weightBad;
  final int goodCount;
  final int badCount;
  final DateTime? createdAt;

  CacaoBatch({
    required this.id,
    required this.status,
    required this.weightGood,
    required this.weightBad,
    required this.goodCount,
    required this.badCount,
    this.createdAt,
  });

  factory CacaoBatch.fromJson(Map<String, dynamic> json) {
    return CacaoBatch(
      id: json['id'].toString(),
      status: json['status'] ?? 'completed',
      weightGood: (json['weight_good_total'] ?? 0).toDouble(),
      weightBad: (json['weight_bad_total'] ?? 0).toDouble(),
      goodCount: json['good_count'] ?? 0,
      badCount: json['bad_count'] ?? 0,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : null,
    );
  }
}
