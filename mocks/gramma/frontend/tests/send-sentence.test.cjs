const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const store = vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname, '../mail-store.js'), 'utf8'), store);

// Thursday 3 December 2026
const morning = new Date(2026, 11, 3, 9, 30);
assert.equal(store.sendSentence(new Date(2026, 11, 3, 18, 0), morning), 'today at 18:00');
assert.equal(store.sendSentence(new Date(2026, 11, 4, 8, 0), morning), 'tomorrow at 08:00', 'sentence case inside a sentence');
assert.equal(store.sendSentence(new Date(2026, 11, 7, 8, 0), morning), 'Mon at 08:00');
assert.equal(store.sendSentence(new Date(2026, 11, 20, 8, 0), morning), '20 Dec at 08:00');
const line = (missing) => store.choiceLine(null, morning, false, missing).text;
assert.equal(line('date'), 'Finish the date');
assert.equal(line('time'), 'Finish the time');
console.log('Send sentence passed');
