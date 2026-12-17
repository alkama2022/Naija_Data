'use strict'
const fs = require('fs')
const path = 'lib/data/repositories/app_repository.dart'
let s = fs.readFileSync(path, 'utf8').replace(/\r\n/g, '\n')

function rep(label, oldStr, newStr) {
  if (!s.includes(oldStr)) throw new Error('MISSING: ' + label + '\n' + oldStr.slice(0,120))
  s = s.split(oldStr).join(newStr)
  console.log('  OK  ' + label)
}

// 1. Remove MockData import
rep('mock import',
  "import 'package:data_naija_app/data/mock/mock_data.dart';",
  "// MockData import removed — production repository initialises with empty state."
)

// 2. Seed from empty state instead of MockData
rep('transactions init',
  "  final List<TransactionModel> _transactions = List.from(MockData.transactions);",
  "  final List<TransactionModel> _transactions = [];"
)
rep('notifications init',
  "  final List<NotificationModel> _notifications =\n      List.from(MockData.notifications);",
  "  final List<NotificationModel> _notifications = [];"
)
rep('balance init',
  "  int _balance = MockData.defaultUser.balance;",
  "  int _balance = 0;"
)
rep('referralBonus init',
  "  int _referralBonus = MockData.defaultUser.referralBonus;",
  "  int _referralBonus = 0;"
)

// 3. friends getter — return empty list (backend provides real data)
rep('friends getter',
  "  List<ReferralFriend> get friends => MockData.friends;",
  "  List<ReferralFriend> get friends => const [];"
)

// 4. remove MockData reference from moveReferralBonus
rep('moveReferralBonus min check',
  "    if (bonus < MockData.referralMin) return false;",
  "    if (bonus <= 0) return false;"
)

// 5. reset() — use zero values instead of MockData
rep('reset balance',
  "    _balance = MockData.defaultUser.balance;",
  "    _balance = 0;"
)
rep('reset referralBonus',
  "    _referralBonus = MockData.defaultUser.referralBonus;",
  "    _referralBonus = 0;"
)
rep('reset transactions',
  "    _transactions\n      ..clear()\n      ..addAll(MockData.transactions);",
  "    _transactions.clear();"
)
rep('reset notifications',
  "    _notifications\n      ..clear()\n      ..addAll(MockData.notifications);",
  "    _notifications.clear();"
)

// 6. referral import — might be unused after friends fix; keep it since ReferralFriend type is used
fs.writeFileSync(path, s)
console.log('\napp_repository.dart patched — MockData removed')
