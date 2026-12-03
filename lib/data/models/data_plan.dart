/// A single data bundle plan.
///
/// Represents a backend bundle and its current verified sell price.
class DataPlanModel {
  final String? id;
  final String? type;
  final String gb;
  final String days;
  final int price;
  final bool available;
  final bool isHot;

  const DataPlanModel({
    this.id,
    this.type,
    required this.gb,
    required this.days,
    required this.price,
    this.available = true,
    this.isHot = false,
  });

  factory DataPlanModel.fromBackend(Map<String, dynamic> json) {
    final available = json['available'] != false;
    final price = json['price'];
    if (!available) {
      if (price != null) {
        throw const FormatException('Unavailable plan exposed a price.');
      }
      return DataPlanModel(
        id: json['id'] as String?,
        type: json['type'] as String?,
        gb: json['gb'] as String? ?? '',
        days: json['days'] as String? ?? '',
        price: 0,
        available: false,
        isHot: json['isHot'] == true,
      );
    }
    if (price is! num ||
        !price.isFinite ||
        price <= 0 ||
        price != price.toInt()) {
      throw const FormatException('Data plan has an invalid price.');
    }
    return DataPlanModel(
      id: json['id'] as String?,
      type: json['type'] as String?,
      gb: json['gb'] as String? ?? '',
      days: json['days'] as String? ?? '',
      price: price.toInt(),
      available: true,
      isHot: json['isHot'] == true,
    );
  }
}
