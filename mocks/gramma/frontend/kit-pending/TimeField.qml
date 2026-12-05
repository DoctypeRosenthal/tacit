// SPDX-License-Identifier: LGPL-3.0-or-later
import QtQuick
import Tacit.Kit
import "segments.js" as Segments

// A time of day typed as "hh:mm" on the 24-hour clock. A SegmentedField: "9" is "09" and moves on to the minutes,
// Up and Down count a part by one (an empty hour starts at this hour, empty minutes at 00).
// `time` is { hours, minutes }, or null while a part is missing. `setTime(hours, minutes)` fills the parts.
SegmentedField {
    id: field
    readonly property var layout: Segments.timeParts({hours: qsTr("hh"), minutes: qsTr("mm")})
    readonly property var time: Segments.timeOf(parts, values)

    function setTime(hours, minutes) {
        values = hours === undefined || hours === null ? ["", ""] : Segments.timeValues(hours, minutes);
    }

    parts: layout.parts
    mark: layout.mark
    label: qsTr("Time")
    startValue: key => key === "hours" ? new Date().getHours() : 0
}
