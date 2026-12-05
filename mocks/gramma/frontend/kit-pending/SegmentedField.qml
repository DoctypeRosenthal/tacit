// SPDX-License-Identifier: LGPL-3.0-or-later
import QtQuick
import Tacit.Kit
import "segments.js" as Segments

// A field typed in parts, a date's or a time's: Field's look (36 high, the faint wash, the accent ring while it has
// the keyboard), the parts side by side with the mark between them. An empty part shows its letters ("dd") in the
// faint ink, a typed digit is in the main ink; the part the keys go to has a bar of the accent under it.
// A part begun shows its digits and, in the faint ink, the letters for those still to come ("1d"), so it keeps its
// shape and shows where the next digit goes. A part is as wide as what it shows and never narrower than its digits in
// tabular figures: whole parts stand evenly, and letters wider than digits ("mm") never reach over a mark. Typing a
// part's last digit can draw the marks after it in by a few pixels.
// Typing fills the part and moves on by itself when it is full or no further digit could fit (a day of 4 is "04");
// the mark (".", "/", ":") finishes a part early. Backspace takes the last digit, going back into the part before
// when this one is empty; Delete empties the part. Left and Right move between parts, Up and Down count the part
// up and down, round from the largest to the smallest (`startValue(key)` is where an empty part starts). Enter
// sends `accepted`; a typed last digit sends `filled`, so a form can move on to the next field. A press on a part
// puts the caret there.
// `parts` and `mark` come from segments.js (DateField and TimeField set them); `values` holds one string of digits
// per part. `missing` is the key of the first part not yet whole ("" when all are); `order` names the parts in words,
// in the order they are typed ("Day, month and year"). `error` puts the ring (always shown)
// and the bar in the risk ink; the digits stay in the main ink, to be read and put right. `enabled: false` shows the
// words in the faint ink and takes no keys. A screen reader hears an editable text named `label`, its text the parts
// as typed.
Item {
    id: field
    property var parts: []
    property string mark: "/"
    property var values: parts.map(() => "")
    property int index: 0
    property bool error: false
    property string label
    property string previewState: ""
    property var startValue: key => undefined
    signal edited()
    signal filled()
    signal accepted()

    readonly property bool hovered: enabled && (hover.hovered || previewState === "hover")
    readonly property bool typing: activeFocus || previewState === "focus"
    readonly property string text: values.join(mark)
    readonly property string missing: {
        const at = parts.findIndex((part, i) => (values[i] ?? "").length < part.length);
        return at < 0 ? "" : parts[at].key;
    }
    // The parts in words, in the order they are typed ("Day, month and year"), for a form to say what goes where.
    readonly property string order: {
        const names = {day: qsTr("day"), month: qsTr("month"), year: qsTr("year"), hours: qsTr("hours"),
            minutes: qsTr("minutes")};
        const words = parts.map(part => names[part.key] ?? part.key);
        const list = words.length === 3 ? qsTr("%1, %2 and %3").arg(words[0]).arg(words[1]).arg(words[2])
            : words.length === 2 ? qsTr("%1 and %2").arg(words[0]).arg(words[1]) : words.join("");
        return list.charAt(0).toUpperCase() + list.slice(1);
    }

    implicitWidth: row.implicitWidth + 2 * Kit.tokens.space.m
    implicitHeight: Kit.tokens.height.field
    activeFocusOnTab: enabled
    Accessible.role: Accessible.EditableText
    Accessible.name: label
    Accessible.description: error ? qsTr("Error: the entry is not valid") : ""
    Accessible.readOnly: !enabled

    function focusIn() { forceActiveFocus(); }
    function apply(result) {
        const changed = JSON.stringify(result.values) !== JSON.stringify(values);
        values = result.index !== index ? Segments.settle(parts, result.values, index) : result.values;
        index = result.index;
        if (changed)
            edited();
    }
    function moveTo(target) {
        const next = Math.max(0, Math.min(parts.length - 1, target));
        values = Segments.settle(parts, values, index);
        index = next;
    }

    onActiveFocusChanged: {
        if (activeFocus) {
            const empty = values.findIndex(value => value === "");
            index = empty < 0 ? 0 : empty;
        } else {
            values = Segments.settle(parts, values, index);
        }
    }

    Keys.onPressed: event => {
        Kit.focusVisible = true;
        if (!field.enabled)
            return;
        const text = event.text;
        if (text.length === 1 && text >= "0" && text <= "9") {
            const last = field.index === field.parts.length - 1;
            const result = Segments.typeDigit(field.parts, field.values, field.index, text);
            field.apply(result);
            if (last && field.values[field.index].length >= field.parts[field.index].length)
                field.filled();
        } else if (text.length === 1 && (text === field.mark || "./-:".includes(text))) {
            field.apply(Segments.typeMark(field.parts, field.values, field.index));
        } else if (event.key === Qt.Key_Backspace) {
            field.apply(Segments.erase(field.values, field.index));
        } else if (event.key === Qt.Key_Delete) {
            const next = field.values.slice();
            next[field.index] = "";
            field.apply({values: next, index: field.index});
        } else if (event.key === Qt.Key_Left) {
            field.moveTo(field.index - 1);
        } else if (event.key === Qt.Key_Right) {
            field.moveTo(field.index + 1);
        } else if (event.key === Qt.Key_Home) {
            field.moveTo(0);
        } else if (event.key === Qt.Key_End) {
            field.moveTo(field.parts.length - 1);
        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
            field.apply(Segments.step(field.parts, field.values, field.index, event.key === Qt.Key_Up ? 1 : -1,
                field.startValue(field.parts[field.index].key)));
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            field.values = Segments.settle(field.parts, field.values, field.index);
            field.accepted();
        } else {
            return;
        }
        event.accepted = true;
    }

    Rectangle {
        anchors.fill: parent
        radius: Kit.tokens.radius.slab
        color: Kit.tokens.inkMain
        opacity: field.hovered && !field.typing ? Kit.tokens.wash.action + Kit.tokens.wash.hover : Kit.tokens.wash.action
        Behavior on opacity { NumberAnimation { duration: Kit.ms(Kit.tokens.motion.hover.ms) } }
    }
    FocusRing {
        shown: field.enabled && (field.typing || field.error); corner: Kit.tokens.radius.slab
        border.color: field.error ? Kit.tokens.risk : Kit.tokens.accent
    }

    Row {
        id: row
        x: Kit.tokens.space.m
        anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: field.parts
            delegate: Row {
                id: part
                required property var modelData
                required property int index
                readonly property string value: field.values[index] ?? ""
                readonly property bool current: field.typing && field.index === index

                TacitText {
                    visible: part.index > 0
                    text: field.mark
                    ink: field.enabled ? "faint" : "quiet"
                    cut: "numbers"
                }
                Item {
                    objectName: "part-" + part.modelData.key
                    // as wide as what it shows, and never narrower than its digits: a whole part keeps the width
                    // of its digits in tabular figures, and letters wider than digits never reach over a mark
                    width: Math.ceil(Math.max(digits.advanceWidth, shown.advanceWidth))
                    height: words.implicitHeight
                    TextMetrics { id: digits; font: words.font; text: "0".repeat(part.modelData.length) }
                    TextMetrics { id: shown; font: words.font; text: part.value + part.modelData.hint.slice(part.value.length) }
                    // The part the keys go to: a bar of the accent under it, where a caret would be (a wash on the
                    // digits read as a selection, or as a fault in the drawing).
                    Rectangle {
                        objectName: "caret-" + part.modelData.key
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: -2
                        width: parent.width
                        height: 2
                        radius: 1
                        color: field.error ? Kit.tokens.risk : Kit.tokens.accent
                        visible: part.current
                    }
                    // The digits typed, then the letters for those still to come ("1d"), each in its own ink.
                    TacitText {
                        id: words
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        cut: "numbers"
                        textFormat: Text.StyledText
                        text: '<font color="' + (field.enabled ? Kit.tokens.inkMain : Kit.tokens.inkFaint) + '">' + part.value
                            + '</font><font color="' + (field.enabled ? Kit.tokens.inkFaint : Kit.tokens.quiet) + '">'
                            + part.modelData.hint.slice(part.value.length)
                            + '</font>'
                    }
                    TapHandler {
                        enabled: field.enabled
                        onTapped: {
                            Kit.focusVisible = false;
                            field.forceActiveFocus(Qt.MouseFocusReason);
                            field.moveTo(part.index);
                        }
                    }
                }
            }
        }
    }
    HoverHandler { id: hover; cursorShape: Qt.IBeamCursor }
}
