/// Represents a saved phone number with a custom label for the customer.
class SavedPhone {
  final String id;
  final String label;
  final String phone;
  final String formattedPhone;

  SavedPhone({
    required this.id,
    required this.label,
    required this.phone,
  }) : formattedPhone = _formatPhone(phone);

  static String _formatPhone(String phone) {
    // Nigerian format: 070 123 4567 (11 digits starting with 07/08/09)
    if (phone.length >= 11) {
      return '${phone.substring(0, 3)} ${phone.substring(3, 6)} ${phone.substring(6, 11)}';
    }
    return phone;
  }

  /// Create a SavedPhone from a Map (typically from API response).
  factory SavedPhone.fromMap(Map<String, dynamic> map) {
    final phone = map['phone'] as String;
    final label = map['label'] as String? ?? 'My Number';
    final id = map['id'] as String?;
    return SavedPhone(
      id: id ?? '',
      label: label,
      phone: phone,
    );
  }

  /// Convert to Map for API serialization.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'label': label,
      'phone': phone,
    };
  }

  @override
  String toString() => 'SavedPhone(label: $label, phone: $phone)';
}
