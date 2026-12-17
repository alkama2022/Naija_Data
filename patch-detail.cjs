'use strict'
const fs = require('fs')
const path = 'lib/presentation/screens/auto_buy_detail_screen.dart'
let s = fs.readFileSync(path, 'utf8').replace(/\r\n/g, '\n')

// Replace every remaining reference to the old network object with
// AutoBuyCard.networkBgColor which we just added as a public static.
s = s.replace(/_networkColorFor\(schedule\.network\)/g, 'AutoBuyCard.networkBgColor(schedule.network)')
s = s.replace(/_networkColorFor\([^)]+\)/g, 'AutoBuyCard.networkBgColor(schedule.network)')

// network.abbreviation -> derive from schedule.network
s = s.replace(/network\.abbreviation/g, 'schedule.network.length >= 2 ? schedule.network.substring(0, 2).toUpperCase() : schedule.network.toUpperCase()')
s = s.replace(/network\.bgColor/g, 'AutoBuyCard.networkBgColor(schedule.network)')
s = s.replace(/network\.fgColor/g, 'Colors.white')

// Add import for auto_buy_card if not present
if (!s.includes("import 'package:data_naija_app/presentation/widgets/auto_buy_card.dart'")) {
  s = s.replace(
    "import 'package:data_naija_app/presentation/widgets/",
    "import 'package:data_naija_app/presentation/widgets/auto_buy_card.dart';\nimport 'package:data_naija_app/presentation/widgets/"
  )
}

fs.writeFileSync(path, s)
console.log('auto_buy_detail_screen.dart patched')
