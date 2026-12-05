// SPDX-License-Identifier: LGPL-3.0-or-later
.pragma library

// The rules of a field typed in parts (a date's day, month and year; a time's hours and minutes): which parts in
// which order, what each takes, and what a key does to them. Pure functions, so SegmentedField stays a view and the
// rules can be tested on their own.
//
// A part is { key, length, min, max, hint }: `length` digits at most, a value from `min` to `max`, `hint` the letters
// shown while it is empty. Values are strings of digits ("" while empty), one per part.

// The parts of a date in the locale's order, and the mark between them, from a Qt short date format such as
// "dd.MM.yy", "M/d/yy" or "yyyy-MM-dd". The year is always typed with two digits. `hints` names the letters per part.
function dateParts(format, hints) {
    const words = hints || {day: "dd", month: "mm", year: "yy"};
    const order = [];
    for (const ch of String(format)) {
        const key = ch === "d" ? "day" : ch === "M" ? "month" : ch === "y" ? "year" : "";
        if (key && order.indexOf(key) < 0)
            order.push(key);
    }
    for (const key of ["day", "month", "year"])
        if (order.indexOf(key) < 0)
            order.push(key);
    const mark = (String(format).match(/[^dMy\s]/) || ["/"])[0];
    const spec = {day: {min: 1, max: 31}, month: {min: 1, max: 12}, year: {min: 0, max: 99}};
    return {
        parts: order.map(key => ({key: key, length: 2, min: spec[key].min, max: spec[key].max, hint: words[key]})),
        mark: mark
    };
}

// The parts of a time of day on the 24-hour clock.
function timeParts(hints) {
    const words = hints || {hours: "hh", minutes: "mm"};
    return {
        parts: [{key: "hours", length: 2, min: 0, max: 23, hint: words.hours},
                {key: "minutes", length: 2, min: 0, max: 59, hint: words.minutes}],
        mark: ":"
    };
}

function pad(value, length) {
    return String(value).padStart(length, "0");
}

// A digit typed into part `index`. Returns { values, index }: the part the caret is in afterwards. A part moves on
// when it is full, or when no further digit could make a value it takes (a day of 4: no day 40 or more, so "04").
// A digit that would make the value too large starts the part again.
function typeDigit(parts, values, index, digit) {
    const part = parts[index];
    const next = values.slice();
    let text = next[index].length >= part.length ? "" : next[index];
    if (text !== "" && Number(text + digit) > part.max)
        text = "";
    text += digit;
    let done = text.length >= part.length;
    if (!done && Number(text) * 10 > part.max) {
        text = pad(text, part.length);
        done = true;
    }
    next[index] = text;
    return {values: next, index: done ? Math.min(index + 1, parts.length - 1) : index, moved: done && index + 1 < parts.length};
}

// The mark typed in part `index` (a dot, a slash, a colon): a part with a digit in it is finished ("4." is "04.")
// and the caret moves on; an empty part stays.
function typeMark(parts, values, index) {
    if (values[index] === "" || index + 1 >= parts.length)
        return {values: values, index: index};
    const next = values.slice();
    next[index] = pad(next[index], parts[index].length);
    return {values: next, index: index + 1};
}

// Backspace: the last digit of the part goes; in an empty part, the caret goes back and takes the previous one's.
function erase(values, index) {
    const next = values.slice();
    let at = index;
    if (next[at] === "" && at > 0)
        at -= 1;
    next[at] = next[at].slice(0, -1);
    return {values: next, index: at};
}

// Up or Down on a part: one more or less, round from the largest to the smallest. An empty part starts at `start`.
function step(parts, values, index, delta, start) {
    const part = parts[index];
    const next = values.slice();
    const span = part.max - part.min + 1;
    const current = next[index] === "" ? Number(start ?? part.min) - delta : Number(next[index]);
    next[index] = pad(((current - part.min + delta) % span + span) % span + part.min, part.length);
    return {values: next, index: index};
}

// Leaving a part (the caret moves on or the field loses the keyboard): one digit is padded ("4" is "04").
function settle(parts, values, index) {
    if (values[index] === "" || values[index].length >= parts[index].length)
        return values;
    const next = values.slice();
    next[index] = pad(Number(next[index]) < parts[index].min ? parts[index].min : next[index], parts[index].length);
    return next;
}

function byKey(parts, values) {
    const result = {};
    parts.forEach((part, i) => { result[part.key] = values[i]; });
    return result;
}

// The date the parts make, or null while it is not whole or not a real date (31 April). Two-digit years are in
// this century.
function dateOf(parts, values) {
    const v = byKey(parts, values);
    if ([v.day, v.month, v.year].some(text => !text || text.length < 2))
        return null;
    const date = new Date(2000 + Number(v.year), Number(v.month) - 1, Number(v.day));
    return date.getDate() === Number(v.day) && date.getMonth() === Number(v.month) - 1 ? date : null;
}

// The values for a date, in the parts' order.
function dateValues(parts, date) {
    return parts.map(part => part.key === "day" ? pad(date.getDate(), 2)
        : part.key === "month" ? pad(date.getMonth() + 1, 2) : pad(date.getFullYear() % 100, 2));
}

// { hours, minutes } the parts make, or null while either is missing.
function timeOf(parts, values) {
    const v = byKey(parts, values);
    if (!v.hours || !v.minutes || v.hours.length < 2 || v.minutes.length < 2)
        return null;
    return {hours: Number(v.hours), minutes: Number(v.minutes)};
}

function timeValues(hours, minutes) {
    return [pad(hours, 2), pad(minutes, 2)];
}
