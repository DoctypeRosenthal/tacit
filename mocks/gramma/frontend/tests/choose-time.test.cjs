const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const store = vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname, '../mail-store.js'), 'utf8'), store);

// Thursday 3 December 2026, 10:00
const now = new Date(2026, 11, 3, 10, 0);
const line = (at, noSuchDay) => {
    const result = store.choiceLine(at, now, noSuchDay);
    return [result.ok, result.risk, result.text];
};
assert.deepEqual(line(new Date(2026, 11, 4, 8, 0)), [true, false, 'Friday 4 December, in 22 hours']);
assert.deepEqual(line(new Date(2026, 11, 3, 10, 45)), [true, false, 'Thursday 3 December, in 45 minutes']);
assert.deepEqual(line(new Date(2026, 11, 3, 11, 0)), [true, false, 'Thursday 3 December, in 1 hour']);
assert.deepEqual(line(new Date(2026, 11, 10, 8, 0)), [true, false, 'Thursday 10 December, in 7 days']);
assert.deepEqual(line(new Date(2027, 0, 4, 8, 0)), [true, false, 'Monday 4 January 2027, in 32 days'],
    'another year is said');
assert.deepEqual(line(new Date(2026, 11, 3, 7, 30)), [false, true, 'That time has passed. Pick a later time.']);
assert.deepEqual(line(new Date(2028, 0, 1, 8, 0)), [false, true, 'That is more than a year away. Pick an earlier day.']);
assert.deepEqual(line(null), [false, false, 'Type the day and the time']);
assert.deepEqual(line(null, true), [false, true, 'There is no such day. Check the day and the month.']);
console.log('Choose time passed');
