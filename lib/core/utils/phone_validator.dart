/// Validates a Nigerian mobile number.
/// Matches all valid Nigerian number prefixes:
/// 050, 051, 054, 055, 056, 057, 058, 059,
/// 070, 071, 072, 073, 074, 075, 076, 077, 078, 079,
/// 080, 081, 082, 083, 084, 085, 086, 087, 088, 089,
/// 090, 091, 092, 093, 094, 095, 096, 097, 098, 099
bool isValidNigerianPhone(String? value) {
  if (value == null || value.isEmpty) return false;
  final digits = value.replaceAll(RegExp(r'\D'), '');
  // Nigerian mobile numbers use 11 digits, including a leading zero.
  // Landlines and short codes are deliberately rejected.
  return RegExp(r'^0(?:5\d|7\d|8\d|9\d)\d{8}$').hasMatch(digits);
}
