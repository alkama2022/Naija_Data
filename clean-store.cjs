'use strict'
const fs = require('fs')
const path = 'lib/presentation/widgets/app_store.dart'
let s = fs.readFileSync(path, 'utf8')
s = s.replace(/\s*_rememberedPassword\s*=\s*[^;]+;/g, '')
s = s.replace(/\s*String\? _rememberedPassword;/g, '')
fs.writeFileSync(path, s)
console.log('done')
