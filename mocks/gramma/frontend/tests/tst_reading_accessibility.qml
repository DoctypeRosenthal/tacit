import QtQuick
import QtTest
import Gramma.Html
import ".." as Mail

Item {
    width: 640
    height: 480

    Mail.SelectableMailText {
        id: body
        width: parent.width
        ink: "main"
        query: "Second"
        source: "First paragraph\n\nSecond paragraph"
    }

    TextEdit { id: pasteTarget }
    LiteHtmlItem { id: renderer }

    TestCase {
        name: "ReadingAccessibility"
        when: windowShown

        function test_copyAcrossParagraphs() {
            verify(body.selectByMouse);
            body.forceActiveFocus();
            keySequence(StandardKey.SelectAll);
            compare(body.selectedText.replace(/[\n\u2028\u2029]+/g, "\n"), "First paragraph\nSecond paragraph");
            keySequence(StandardKey.Copy);
            pasteTarget.paste();
            compare(pasteTarget.text.replace(/[\n\u2028\u2029]+/g, "\n"), "First paragraph\nSecond paragraph");
        }

        function test_smartInkKeepsReadableTextAndAuthoredBackground() {
            const source = '<style>p{color:rgb(5, 5, 5)} b{color:#fff}</style>'
                + '<p style="color: #111">Dark <font color="navy">navy</font></p>';
            const adjusted = renderer.lightenDarkText(source, "#eeeeee", "#202020");
            verify(adjusted !== source);
            verify(!adjusted.includes("rgb(5, 5, 5)"));
            verify(!adjusted.includes("color: #111"));
            verify(!adjusted.includes('color="navy"'));
            verify(adjusted.includes("color:#fff"));
            const stationery = '<body style="background:white;color:black">Mail</body>';
            compare(renderer.lightenDarkText(stationery, "#eeeeee", "#202020"), stationery);
            compare(renderer.lightenDarkText(source, "#111111", "#eeeeee"), source);
        }
    }
}
