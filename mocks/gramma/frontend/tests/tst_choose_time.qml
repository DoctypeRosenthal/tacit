import QtQuick
import QtTest
import Tacit.Kit as K
import ".." as Mail

Item {
    id: fixture
    width: 1150
    height: 850

    // What opens the chooser: it stands at the anchor's right edge, as under a word in a header.
    Item {
        id: anchor
        x: 700
        y: 300
        width: 120
        height: 32
    }
    Component {
        id: chooserComponent
        Mail.TimeChooser {
            property var picked: []
            heading: "Bring it back"
            word: "Choose"
            onChosen: at => picked = picked.concat([at])
        }
    }

    TestCase {
        name: "ChooseTime"
        when: windowShown

        // Opens a chooser at tomorrow 08:00, below the anchor or, `upward`, above it.
        function prepare(upward) {
            const chooser = createTemporaryObject(chooserComponent, fixture);
            const start = new Date();
            chooser.openAt(anchor, anchor.width, upward ? 0 : anchor.height,
                new Date(start.getFullYear(), start.getMonth(), start.getDate() + 1, 8, 0), upward);
            tryVerify(() => chooser.opened);
            const date = findChild(chooser.contentItem, "chooserDate");
            tryVerify(() => date.activeFocus, 1000, "the day takes the keys first");
            return {chooser, date};
        }

        // Types a date into the field in whatever order the locale gives its parts.
        function typeDate(field, date) {
            const digits = {day: date.getDate(), month: date.getMonth() + 1, year: date.getFullYear() % 100};
            for (const part of field.parts)
                for (const ch of String(digits[part.key]).padStart(2, "0"))
                    keyClick(ch);
        }

        function test_takesATypedDayAndTime() {
            const {chooser, date} = prepare();
            const time = findChild(chooser.contentItem, "chooserTime");
            const tomorrow = new Date();
            tomorrow.setDate(tomorrow.getDate() + 1);
            compare(date.date.getDate(), tomorrow.getDate(), "it starts at tomorrow");
            compare(time.text, "08:00");
            const day = new Date();
            day.setDate(day.getDate() + 3);
            typeDate(date, day);
            verify(time.activeFocus, "the year hands on to the time");
            keyClick("1"); keyClick("7"); keyClick("3"); keyClick("0");
            verify(findChild(chooser.contentItem, "chooserLine").text.endsWith("days"));
            keyClick(Qt.Key_Return);
            tryVerify(() => !chooser.opened);
            compare(chooser.picked.length, 1);
            compare(chooser.picked[0].getTime(), new Date(day.getFullYear(), day.getMonth(), day.getDate(), 17, 30).getTime());
        }

        function test_aPassedTimeIsNotTaken() {
            const {chooser, date} = prepare();
            typeDate(date, new Date(Date.now() - 2 * 86400000));
            keyClick(Qt.Key_Return);
            compare(findChild(chooser.contentItem, "chooserLine").text, "That day has passed.\nPick today or later.", "it names the field at fault");
            verify(findChild(chooser.contentItem, "chooserConfirm").waiting);
            verify(chooser.opened, "it stays open to be put right");
            verify(date.activeFocus, "Enter hands the keys to the field at fault");
            compare(chooser.picked.length, 0);
            const today = new Date();
            if (today.getHours() > 0 || today.getMinutes() > 0) {
                date.forceActiveFocus();
                typeDate(date, today);
                keyClick("0"); keyClick("0"); keyClick("0"); keyClick("0");
                compare(findChild(chooser.contentItem, "chooserLine").text, "That time has passed.\nPick a later time.", "earlier today: the time");
            }
            keyClick(Qt.Key_Escape);
            tryVerify(() => !chooser.opened);
            compare(chooser.picked.length, 0, "Esc chooses nothing");
        }

        function test_whatIsMissingIsSaidOnEnter() {
            const {chooser, date} = prepare();
            keyClick("1");
            keyClick(Qt.Key_Backspace);
            const line = findChild(chooser.contentItem, "chooserLine");
            compare(line.text, "", "no correction while typing");
            keyClick(Qt.Key_Return);
            compare(line.text, "Finish the date", "Enter asks for what is missing");
            verify(chooser.opened);
            keyClick(Qt.Key_Escape);
        }

        function test_keepsItsSizeWhileTyping() {
            const {chooser, date} = prepare();
            const height = chooser.contentItem.height;
            keyClick("1");
            wait(100);
            waitForRendering(fixture);
            compare(chooser.contentItem.height, height, "the empty line keeps its room");
            keyClick(Qt.Key_Escape);
        }

        function test_whatGoesWhereIsSaidWhileTyping() {
            const {chooser, date} = prepare();
            const hint = findChild(chooser.contentItem, "chooserHint");
            verify(!hint.visible, "a whole day and time is said instead");
            keyClick("1");
            verify(hint.visible);
            compare(hint.text, date.order);
            keyClick(Qt.Key_Escape);
        }

        function test_keepsItsWidthWhenItSaysWhatIsWrong() {
            const {chooser, date} = prepare();
            const width = chooser.contentItem.width;
            const left = chooser.x;
            typeDate(date, new Date(Date.now() - 2 * 86400000));
            keyClick(Qt.Key_Return);
            compare(findChild(chooser.contentItem, "chooserLine").text, "That day has passed.\nPick today or later.");
            waitForRendering(fixture);
            compare(chooser.contentItem.width, width, "the longest line was made room for");
            compare(chooser.x, left, "its edges stay where they are");
            keyClick(Qt.Key_Escape);
        }

        function test_theHintStandsInsideTheSurface() {
            const {chooser, date} = prepare();
            keyClick("1");
            const hint = findChild(chooser.contentItem, "chooserHint");
            tryVerify(() => hint.visible);
            waitForRendering(fixture);
            const at = hint.mapToItem(chooser.contentItem, 0, 0);
            compare(at.x, date.mapToItem(chooser.contentItem, 0, 0).x, "under the fields, from their left edge");
            verify(at.x + hint.width <= chooser.contentItem.width, "inside the surface");
            keyClick(Qt.Key_Escape);
        }

        function test_opensUpwardsAboveItsWord() {
            const {chooser} = prepare(true);
            verify(chooser.y < 0, "it opens above what opened it");
            keyClick(Qt.Key_Return);
            tryVerify(() => !chooser.opened);
            const tomorrow = new Date();
            compare(chooser.picked[0].getTime(),
                new Date(tomorrow.getFullYear(), tomorrow.getMonth(), tomorrow.getDate() + 1, 8, 0).getTime(), "it starts where it was opened");
        }
    }
}
