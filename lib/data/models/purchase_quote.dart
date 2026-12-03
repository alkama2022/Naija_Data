class PurchaseQuote {
  const PurchaseQuote({
    required this.quoteId,
    required this.planId,
    required this.sellingPrice,
    required this.expiresAt,
  });

  final String quoteId;
  final String planId;
  final int sellingPrice;
  final DateTime expiresAt;

  factory PurchaseQuote.fromJson(Map<String, dynamic> json) {
    final quoteId = json['quoteId'];
    final sellingPrice = json['sellingPrice'];
    final expiresAt = json['expiresAt'];
    final plan = json['plan'];
    final planId = json['planId'] ?? (plan is Map ? plan['id'] : null);
    final parsedExpiry =
        expiresAt is String ? DateTime.tryParse(expiresAt) : null;

    if (quoteId is! String ||
        quoteId.isEmpty ||
        planId is! String ||
        planId.isEmpty ||
        sellingPrice is! num ||
        !sellingPrice.isFinite ||
        sellingPrice <= 0 ||
        sellingPrice != sellingPrice.toInt() ||
        parsedExpiry == null) {
      throw const FormatException('Price quote is invalid.');
    }

    return PurchaseQuote(
      quoteId: quoteId,
      planId: planId,
      sellingPrice: sellingPrice.toInt(),
      expiresAt: parsedExpiry,
    );
  }
}
