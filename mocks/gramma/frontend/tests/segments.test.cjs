const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const context = vm.createContext({});
const source = fs.readFileSync(path.join(__dirname, '../kit-pending/segments.js'), 'utf8').replace(/^\.pragma library$/m, '');
vm.runInContext(source, context);
const s = context;
const plain = value => JSON.parse(JSON.stringify(value));

// Locale order and mark
const de = s.dateParts('dd.MM.yy');
assert.deepEqual(plain(de.parts.map(part => part.key)), ['day', 'month', 'year']);
assert.equal(de.mark, '.');
const us = s.dateParts('M/d/yy');
assert.deepEqual(plain(us.parts.map(part => part.hint)), ['mm', 'dd', 'yy']);
assert.equal(us.mark, '/');
const iso = s.dateParts('yyyy-MM-dd');
assert.deepEqual(plain(iso.parts.map(part => part.key)), ['year', 'month', 'day']);
assert.equal(iso.mark, '-');

// Typing a whole date moves on part by part
let state = {values: ['', '', ''], index: 0};
for (const digit of '041226')
    state = s.typeDigit(de.parts, state.values, state.index, digit);
assert.deepEqual(plain(state.values), ['04', '12', '26']);
assert.equal(state.index, 2);
assert.equal(s.dateOf(de.parts, state.values).getTime(), new Date(2026, 11, 4).getTime());

// A digit that cannot start a two-digit value finishes the part at once
state = s.typeDigit(de.parts, ['', '', ''], 0, '4');
assert.deepEqual(plain(state.values), ['04', '', '']);
assert.equal(state.index, 1, 'a day of 4 cannot become 40: it moves on');
state = s.typeDigit(de.parts, ['', '', ''], 1, '2');
assert.deepEqual(plain(state.values), ['', '02', ''], 'a month of 2 moves on');
state = s.typeDigit(de.parts, ['', '', ''], 1, '1');
assert.equal(state.index, 1, 'a month of 1 may become 10 to 12: it waits');
state = s.typeDigit(de.parts, ['', '1', ''], 1, '5');
assert.deepEqual(plain(state.values), ['', '05', ''], 'no month 15: the 5 starts the part again, as May');
assert.equal(state.index, 2);

// The mark finishes a part
state = s.typeMark(de.parts, ['3', '', ''], 0);
assert.deepEqual(plain(state.values), ['03', '', '']);
assert.equal(state.index, 1);
assert.equal(s.typeMark(de.parts, ['', '', ''], 0).index, 0, 'an empty part stays');

// Backspace goes back into the previous part
state = s.erase(['04', '', ''], 1);
assert.deepEqual(plain(state.values), ['0', '', '']);
assert.equal(state.index, 0);

// Up and Down go round
assert.deepEqual(plain(s.step(de.parts, ['31', '', ''], 0, 1).values), ['01', '', '']);
assert.deepEqual(plain(s.step(de.parts, ['', '01', ''], 1, -1).values), ['', '12', '']);
assert.deepEqual(plain(s.step(de.parts, ['', '', ''], 0, 1, 4).values), ['04', '', ''], 'an empty part starts where it is told');

// Only real dates
assert.equal(s.dateOf(de.parts, ['31', '04', '27']), null, 'no 31 April');
assert.equal(s.dateOf(de.parts, ['3', '04', '27']), null, 'a part with one digit is not finished');
assert.deepEqual(plain(s.dateValues(us.parts, new Date(2026, 11, 4))), ['12', '04', '26']);

// Times
const time = s.timeParts();
state = {values: ['', ''], index: 0};
for (const digit of '0830')
    state = s.typeDigit(time.parts, state.values, state.index, digit);
assert.deepEqual(plain(s.timeOf(time.parts, state.values)), {hours: 8, minutes: 30});
state = s.typeDigit(time.parts, ['', ''], 0, '7');
assert.deepEqual(plain(state.values), ['07', ''], 'hour 7 cannot become 70: it moves on');
assert.equal(s.typeDigit(time.parts, ['', ''], 0, '2').index, 0, 'hour 2 may become 20 to 23');
assert.deepEqual(plain(s.settle(time.parts, ['9', ''], 0)), ['09', '']);
console.log('Segments passed');
