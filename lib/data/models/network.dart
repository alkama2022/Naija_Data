import 'package:flutter/material.dart';

/// Mobile network carrier configuration.
///
/// Matches the prototype's NETS map:
/// { name: [bgColor, fgColor, abbreviation] }
class NetworkModel {
  final String name;
  final Color bgColor;
  final Color fgColor;
  final String abbreviation;

  const NetworkModel({
    required this.name,
    required this.bgColor,
    required this.fgColor,
    required this.abbreviation,
  });

  factory NetworkModel.fromBackend(Map<String, dynamic> json) {
    return NetworkModel(
      name: json['name'] as String? ?? '',
      abbreviation: json['abbreviation'] as String? ?? '',
      bgColor: _colorFromHex(json['bgColor']),
      fgColor: _colorFromHex(json['fgColor']),
    );
  }

  static Color _colorFromHex(Object? value) {
    if (value is! String ||
        !RegExp(r'^#(?:[\da-fA-F]{6}|[\da-fA-F]{8})$').hasMatch(value)) {
      throw const FormatException('Network has an invalid color.');
    }
    final hex = value.substring(1);
    final colorValue = int.parse(hex, radix: 16);
    return Color(hex.length == 6 ? 0xFF000000 | colorValue : colorValue);
  }
}
