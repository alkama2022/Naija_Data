'use strict'
const fs = require('fs')

// ── auto_buy_card.dart ────────────────────────────────────────────────────────
{
  const path = 'lib/presentation/widgets/auto_buy_card.dart'
  let s = fs.readFileSync(path, 'utf8').replace(/\r\n/g, '\n')

  // Remove MockData import
  s = s.replace(
    "import 'package:data_naija_app/data/mock/mock_data.dart';",
    "// MockData import removed — network colours come from bootstrap data."
  )

  // Replace MockData.networks.firstWhere lookup with a plain string fallback
  // The card only uses the network colour; we fall back to sensible defaults.
  s = s.replace(
    /final network = MockData\.networks\.firstWhere[^;]+;/,
    "final networkColor = _networkColor(schedule.network);"
  )

  // Replace any use of network.bgColor / network.fgColor with the helper
  s = s.replace(/network\.bgColor/g, 'networkColor')
  s = s.replace(/network\.fgColor/g, 'Colors.white')

  // Add a static colour helper at the end of the class (before last closing brace)
  if (!s.includes('_networkColor')) {
    const helperFn =
      "\n  /// Returns a background colour for a network abbreviation so the card\n"
      + "  /// looks correct even before the bootstrap response arrives.\n"
      + "  static Color _networkColor(String network) {\n"
      + "    switch (network.toUpperCase()) {\n"
      + "      case 'MTN':\n"
      + "        return const Color(0xFFFFCC00);\n"
      + "      case 'AIRTEL':\n"
      + "        return const Color(0xFFE40000);\n"
      + "      case 'GLO':\n"
      + "        return const Color(0xFF17A34A);\n"
      + "      case '9MOBILE':\n"
      + "        return const Color(0xFF1F2937);\n"
      + "      default:\n"
      + "        return const Color(0xFF0A7A4C);\n"
      + "    }\n"
      + "  }\n"

    // Insert before the last closing brace of the class
    const lastBrace = s.lastIndexOf('\n}')
    s = s.slice(0, lastBrace) + helperFn + s.slice(lastBrace)
  }

  // Ensure Colors is imported
  if (!s.includes("import 'package:flutter/material.dart'")) {
    s = "import 'package:flutter/material.dart';\n" + s
  }

  fs.writeFileSync(path, s)
  console.log('  OK  auto_buy_card.dart')
}

// ── auto_buy_detail_screen.dart ───────────────────────────────────────────────
{
  const path = 'lib/presentation/screens/auto_buy_detail_screen.dart'
  let s = fs.readFileSync(path, 'utf8').replace(/\r\n/g, '\n')

  s = s.replace(
    "import 'package:data_naija_app/data/mock/mock_data.dart';",
    "// MockData import removed — network colours resolved locally."
  )

  s = s.replace(
    /final network = MockData\.networks\.firstWhere[^;]+;/,
    "final networkColor = _networkColorFor(schedule.network);"
  )

  s = s.replace(/network\.bgColor/g, 'networkColor')
  s = s.replace(/network\.fgColor/g, 'Colors.white')

  if (!s.includes('_networkColorFor')) {
    const helperFn =
      "\nColor _networkColorFor(String network) {\n"
      + "  switch (network.toUpperCase()) {\n"
      + "    case 'MTN':     return const Color(0xFFFFCC00);\n"
      + "    case 'AIRTEL':  return const Color(0xFFE40000);\n"
      + "    case 'GLO':     return const Color(0xFF17A34A);\n"
      + "    case '9MOBILE': return const Color(0xFF1F2937);\n"
      + "    default:        return const Color(0xFF0A7A4C);\n"
      + "  }\n"
      + "}\n"

    // Add before first class declaration
    const classIdx = s.indexOf('\nclass ')
    if (classIdx !== -1) {
      s = s.slice(0, classIdx) + helperFn + s.slice(classIdx)
    }
  }

  fs.writeFileSync(path, s)
  console.log('  OK  auto_buy_detail_screen.dart')
}

console.log('\nauto-buy MockData network references replaced')
