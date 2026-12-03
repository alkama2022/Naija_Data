/// A single data bundle plan.
///
/// Matches the prototype plan entries: [gb, days, price, hot?]
class DataPlanModel {
  final String? id;
  final String? type;
  final String gb;
  final String days;
  final int price;
  final bool isHot;

  const DataPlanModel({
    this.id,
    this.type,
    required this.gb,
    required this.days,
    required this.price,
    this.isHot = false,
  });

  factory DataPlanModel.fromBackend(Map<String, dynamic> json) {
    final price = json['price'];
    if (price is! num || price <= 0) {
      throw const FormatException('Data plan has an invalid price.');
    }
    return DataPlanModel(
      id: json['id'] as String?,
      type: json['type'] as String?,
      gb: json['gb'] as String? ?? '',
      days: json['days'] as String? ?? '',
      price: price.toInt(),
      isHot: json['isHot'] == true,
    );
  }
}
