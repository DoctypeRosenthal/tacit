import QtQuick
import QtTest
import Tacit.Kit as K
import "../kit-pending" as Pending

Item {
    id: fixture
    width: 400
    height: 200

    Component {
        id: dateComponent
        Pending.DateField { locale: Qt.locale("de_DE") }
    }
    Component {
        id: usComponent
        Pending.DateField { locale: Qt.locale("en_US") }
    }
    Component {
        id: timeComponent
        Pending.TimeField {}
    }

    TestCase {
        name: "DateTimeField"
        when: windowShown

        function typeText(text) {
            for (const ch of text)
                keyClick(ch);
        }

        function test_theLocaleSetsTheOrder() {
            const de = createTemporaryObject(dateComponent, fixture);
            compare(de.parts.map(part => part.key), ["day", "month", "year"]);
            compare(de.mark, ".");
            const us = createTemporaryObject(usComponent, fixture);
            compare(us.parts.map(part => part.key), ["month", "day", "year"]);
            compare(us.mark, "/");
        }

        function test_theOrderInWords() {
            compare(createTemporaryObject(dateComponent, fixture).order, "Day, month and year");
            compare(createTemporaryObject(usComponent, fixture).order, "Month, day and year");
            compare(createTemporaryObject(timeComponent, fixture).order, "Hours and minutes");
        }

        function test_typingMovesOnByItself() {
            const field = createTemporaryObject(dateComponent, fixture);
            field.forceActiveFocus();
            typeText("4");
            compare(field.index, 1, "a day of 4 cannot grow, so the month is next");
            typeText("1226");
            compare(field.text, "04.12.26");
            compare(field.date.getDate(), 4);
            compare(field.date.getMonth(), 11);
            compare(field.date.getFullYear(), 2026);
        }

        function test_theLastDigitHandsOn() {
            const date = createTemporaryObject(dateComponent, fixture);
            const time = createTemporaryObject(timeComponent, fixture);
            date.filled.connect(() => time.forceActiveFocus());
            date.forceActiveFocus();
            typeText("311226");
            verify(time.activeFocus, "the time takes the keys after the year");
            typeText("9");
            compare(time.index, 1);
            typeText("30");
            compare(time.time.hours, 9);
            compare(time.time.minutes, 30);
        }

        function test_aDayThatDoesNotExistIsNoDate() {
            const field = createTemporaryObject(dateComponent, fixture);
            field.forceActiveFocus();
            typeText("310427");
            compare(field.text, "31.04.27");
            compare(field.date, null);
        }

        function test_backspaceAndArrows() {
            const field = createTemporaryObject(timeComponent, fixture);
            field.setTime(8, 0);
            field.forceActiveFocus();
            field.index = 1;
            keyClick(Qt.Key_Backspace);
            keyClick(Qt.Key_Backspace);
            compare(field.values, ["08", ""]);
            keyClick(Qt.Key_Backspace);
            compare(field.index, 0, "Backspace in an empty part goes back");
            compare(field.values, ["0", ""]);
            keyClick(Qt.Key_Up);
            compare(field.values[0], "01");
            keyClick(Qt.Key_Down);
            keyClick(Qt.Key_Down);
            compare(field.values[0], "23", "counting goes round");
            keyClick(Qt.Key_Right);
            keyClick(Qt.Key_Up);
            compare(field.values[1], "00", "empty minutes start at 00");
        }

        function test_aPressPutsTheCaretInThePart() {
            const field = createTemporaryObject(dateComponent, fixture);
            field.setDate(new Date(2026, 11, 4));
            waitForRendering(field);
            mouseClick(findChild(field, "part-year"));
            verify(field.activeFocus);
            compare(field.index, 2);
            typeText("7");
            compare(field.values[2], "7");
        }
    }
}
