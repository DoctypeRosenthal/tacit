import QtQuick
import QtQuick.Controls
import Tacit.Kit as K
import "kit-pending" as Pending
import "mail-labels.js" as Labels
import "mail-store.js" as MailStore

// A day and a time typed in. It opens under the action that asks for it, on a menu's surface: its heading in the meta
// ink, the date in the locale's order and the time, the way forward (`word`, Enter) beside them, and a line under them
// saying in the main ink the day and how far off it is, or in the risk ink, with the risk ring on the field at fault,
// why it cannot be used (the day or the time passed, more than a year away, no such day; what happened and what to do,
// a sentence to a line), or, once Enter asked for it, what is still to type; until then, what goes in the field being
// typed in ("Day, month and year"), in the meta ink. It keeps one width, the widest of its fields, a menu it replaces
// (`minimumWidth`) and those lines. Typing the year moves on to the time. Esc or a press elsewhere closes it and
// nothing happens. `chosen(at)` gives the Date.
Popup {
    id: chooser
    property string heading
    property string word
    property date now: new Date()
    signal chosen(var at)

    readonly property var t: K.Kit.tokens
    readonly property var when: {
        const day = dateField.date;
        const time = timeField.time;
        return day && time ? new Date(day.getFullYear(), day.getMonth(), day.getDate(), time.hours, time.minutes) : null;
    }
    readonly property bool noSuchDay: !dateField.date && dateField.values.every(value => value.length === 2)
    // Which field the trouble is in: the day when it is before today or more than a year off, else the time.
    readonly property bool dayWrong: noSuchDay || (!!dateField.date && line.risk
        && (dateField.date < new Date(now.getFullYear(), now.getMonth(), now.getDate()) || when > now))
    // What is still to type is said once Enter asked for it; while typing, the line under the fields stays empty.
    property bool asked: false
    readonly property bool lineShown: line.ok || line.risk || asked
    readonly property var line: MailStore.choiceLine(when, now, noSuchDay,
        dateField.missing ? "date" : timeField.missing ? "time" : "", Labels.timeWords())

    padding: 0
    modal: true
    dim: false
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    // At least as wide as the menu it takes the place of, so it opens where the menu was.
    property real minimumWidth: 0
    // What is wrong and what to do are said one sentence to a line, so the surface stays as narrow as its fields.
    function sentences(text) { return text.replace(/([.।]) +/g, "$1\n"); }
    readonly property string lineSaid: line.risk ? sentences(line.text) : line.text
    // The widest line the line under the fields can say in so many words (a sentence of what is wrong, what is
    // missing, what goes in a field), so the surface keeps one width whatever it says. Only the line naming the day
    // has no set length; a long one wraps inside.
    readonly property real widestLine: {
        const words = Labels.timeWords();
        const day = 86400000;
        const midnight = new Date(now.getFullYear(), now.getMonth(), now.getDate());
        const risks = [MailStore.choiceLine(null, now, true, "", words),
            MailStore.choiceLine(new Date(now.getTime() - 2 * day), now, false, "", words),
            MailStore.choiceLine(midnight, now, false, "", words),
            MailStore.choiceLine(new Date(now.getTime() + 400 * day), now, false, "", words)];
        const said = ["date", "time", ""].map(missing => MailStore.choiceLine(null, now, false, missing, words).text)
            .concat([dateField.order, timeField.order]);
        const symbol = 16 + t.space.xs;
        // QML's JavaScript has no flatMap.
        const widths = [].concat(...risks.map(line => sentences(line.text).split("\n")))
            .map(text => symbol + lineMetrics.advanceWidth(text))
            .concat(said.map(text => lineMetrics.advanceWidth(text)));
        return Math.max(...widths);
    }
    readonly property real innerWidth: Math.ceil(Math.max(fields.implicitWidth, widestLine,
        minimumWidth - 2 * t.space.l))

    // Opens beside `item` with its right edge at `right` and its top at `y` (with `upward`, its bottom edge), filled
    // with `start`, the day under the caret. Both edges follow its size once filled, so it never covers what opened it.
    function openAt(item, right, y, start, upward) {
        chooser.parent = item;
        chooser.x = Qt.binding(() => right - chooser.width);
        chooser.y = upward ? Qt.binding(() => y - chooser.height) : y;
        chooser.now = new Date();
        chooser.asked = false;
        dateField.setDate(start);
        timeField.setTime(start.getHours(), start.getMinutes());
        chooser.open();
        dateField.forceActiveFocus();
        dateField.index = 0;
    }
    function choose() {
        chooser.now = new Date();
        if (!chooser.line.ok) {
            chooser.asked = true;
            // The keys go to the field to put right.
            if (chooser.line.risk)
                (chooser.dayWrong ? dateField : timeField).focusIn();
            return;
        }
        chooser.chosen(chooser.when);
        chooser.close();
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.ApplicationShortcut
        enabled: chooser.opened
        onActivated: chooser.close()
    }
    // "in 22 hours" stays true while it is open.
    Timer {
        interval: 30000
        repeat: true
        running: chooser.opened
        onTriggered: chooser.now = new Date()
    }

    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: K.Kit.ms(chooser.t.motion.fadeFast.ms); easing.type: Easing.BezierSpline; easing.bezierCurve: chooser.t.motion.fadeFast.curve }
        NumberAnimation { property: "scale"; from: 0.96; to: 1; duration: K.Kit.ms(chooser.t.motion.fadeFast.ms); easing.type: Easing.BezierSpline; easing.bezierCurve: chooser.t.motion.fadeFast.curve }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1; to: 0; duration: K.Kit.ms(K.Kit.motion("dismiss").ms) }
    }

    background: null
    contentItem: Rectangle {
        objectName: "timeChooser"
        implicitWidth: chooser.innerWidth + 2 * chooser.t.space.l
        implicitHeight: body.implicitHeight + 2 * chooser.t.space.l
        radius: chooser.t.radius.slab
        color: chooser.t.overlay
        border.width: 1
        border.color: Qt.alpha(chooser.t.inkMain, 0.10)
        Accessible.role: Accessible.Dialog
        Accessible.name: chooser.heading

        Column {
            id: body
            x: chooser.t.space.l
            y: chooser.t.space.l
            spacing: chooser.t.space.m
            K.TacitText { text: chooser.heading; size: "meta"; ink: "overlayMeta" }
            // One step between the fields and the way forward: the ring of the field with the keyboard lies around
            // it, and a smaller step let the two fields read as one.
            Row {
                id: fields
                spacing: chooser.t.space.m
                Pending.DateField {
                    id: dateField
                    objectName: "chooserDate"
                    error: chooser.dayWrong
                    onFilled: timeField.focusIn()
                    onAccepted: chooser.choose()
                }
                Pending.TimeField {
                    id: timeField
                    objectName: "chooserTime"
                    error: !!chooser.when && chooser.line.risk && !chooser.dayWrong
                    onAccepted: chooser.choose()
                }
                K.Slab {
                    objectName: "chooserConfirm"
                    anchors.verticalCenter: parent.verticalCenter
                    tone: "default"
                    filled: true
                    text: chooser.word
                    waiting: !chooser.line.ok
                    onActivated: chooser.choose()
                }
            }
            Row {
                spacing: chooser.t.space.xs
                // One line kept while empty, so the surface does not change size; as wide as the surface. What is
                // wrong takes a second line.
                width: chooser.innerWidth
                height: Math.max(lineMetrics.height, lineText.implicitHeight)
                FontMetrics { id: lineMetrics; font: lineText.font }
                K.Symbol {
                    visible: chooser.line.risk
                    text: "warning"
                    size: 16
                    color: chooser.t.risk
                    y: (lineMetrics.height - height) / 2      // beside the first line
                }
                K.TacitText {
                    id: lineText
                    objectName: "chooserLine"
                    text: chooser.lineShown ? chooser.lineSaid : ""
                    visible: chooser.lineShown          // else the hint takes its place
                    width: chooser.innerWidth - (chooser.line.risk ? 16 + chooser.t.space.xs : 0)
                    wrapMode: Text.WordWrap
                    size: "meta"
                    ink: chooser.line.risk ? "overlayRisk" : chooser.line.ok ? "main" : "overlayMeta"
                }
                // While a field is being typed in and there is nothing yet to say: what goes in it, in order.
                K.TacitText {
                    objectName: "chooserHint"
                    visible: !chooser.lineShown
                    text: timeField.activeFocus ? timeField.order : dateField.order
                    size: "meta"
                    ink: "overlayMeta"
                }
            }
        }
    }
}
