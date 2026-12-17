'use strict'
const fs = require('fs')
const path = 'lib/data/services/api_service.dart'
let s = fs.readFileSync(path, 'utf8').replace(/\r\n/g, '\n')

function rep(label, oldStr, newStr) {
  if (!s.includes(oldStr)) throw new Error('MISSING: ' + label + '\n' + oldStr.slice(0,120))
  s = s.split(oldStr).join(newStr)
  console.log('  OK  ' + label)
}

// 1. updateProfile – pass fingerprintEnabled / balanceHidden
rep('updateProfile signature',
  "  Future<Map<String, dynamic>> updateProfile({\n"
  + "    String? fullName,\n"
  + "    String? email,\n"
  + "  }) async {",
  "  Future<Map<String, dynamic>> updateProfile({\n"
  + "    String? fullName,\n"
  + "    String? email,\n"
  + "    bool? fingerprintEnabled,\n"
  + "    bool? balanceHidden,\n"
  + "  }) async {"
)

rep('updateProfile body',
  "        body: jsonEncode({\n"
  + "          if (fullName != null) 'fullName': fullName,\n"
  + "          if (email != null) 'email': email,\n"
  + "        }),",
  "        body: jsonEncode({\n"
  + "          if (fullName != null) 'fullName': fullName,\n"
  + "          if (email != null) 'email': email,\n"
  + "          if (fingerprintEnabled != null) 'fingerprintEnabled': fingerprintEnabled,\n"
  + "          if (balanceHidden != null) 'balanceHidden': balanceHidden,\n"
  + "        }),"
)

// 2. fundWallet – accept 202 (manual / bank-transfer path returns 202)
rep('fundWallet status check',
  "    if (response.statusCode == 200) return data;\n"
  + "    throw _failureFromResponse(\n"
  + "      response,\n"
  + "      data,\n"
  + "      fallback: 'Wallet funding failed',",
  "    if (response.statusCode == 200 || response.statusCode == 202) return data;\n"
  + "    throw _failureFromResponse(\n"
  + "      response,\n"
  + "      data,\n"
  + "      fallback: 'Wallet funding failed',"
)

fs.writeFileSync(path, s)
console.log('api_service.dart patched')
