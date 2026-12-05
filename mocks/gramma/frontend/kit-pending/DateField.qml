// SPDX-License-Identifier: LGPL-3.0-or-later
import QtQuick
import Tacit.Kit
import "segments.js" as Segments

// A date typed in parts, in the order and with the mark of the person's locale: "dd.mm.yy" in Germany, "mm/dd/yy"
// in the United States, "dd/mm/yy" in Britain. A SegmentedField: typing moves on by itself, Up and Down count a part.
// `date` is the day the parts make (midnight, local time), or null while one is missing or the day does not exist
// (31 April). `setDate(date)` fills the parts. `locale` picks the order (Qt.locale() by default). The year is typed
// with two digits and lies in this century.
SegmentedField {
    id: field
    property var locale: Qt.locale()
    readonly property var layout: Segments.dateParts(locale.dateFormat(Locale.ShortFormat),
        {day: qsTr("dd"), month: qsTr("mm"), year: qsTr("yy")})
    readonly property var date: Segments.dateOf(parts, values)

    function setDate(date) { values = date ? Segments.dateValues(parts, date) : parts.map(() => ""); }

    parts: layout.parts
    mark: layout.mark
    label: qsTr("Date")
    // An empty part starts from today: Up on an empty month is this month.
    startValue: key => {
        const today = new Date();
        return key === "day" ? today.getDate() : key === "month" ? today.getMonth() + 1 : today.getFullYear() % 100;
    }
}
