import QtQuick
import QtTest
import Gramma.Mailbox
import Tacit.Kit as K
import "file:GRAMMA/frontend" as Mail
import "file:GRAMMA/frontend/tests/fixtures/mailbox.js" as Fixture

// The design council's screens: the day-and-time chooser as a person sees it, over the wallpaper and under the notch,
// in the open mail. shoot.sh fills in GRAMMA (this app's folder), OUTDIR and LANGUAGE ("" keeps English).
Item {
    MailLanguage { id: language }
    id: desktop
    width: 1920; height: 1080
    property string shot: ""

    Image {
        anchors.fill: parent
        source: "file:GRAMMA/../../assets/wallpapers/dusk.jpg"
        fillMode: Image.PreserveAspectCrop
    }

    // The notch, as the shell draws it at rest.
    Rectangle {
        id: notch
        anchors.horizontalCenter: parent.horizontalCenter
        y: -radius
        width: 400; height: 40 + radius
        radius: 14
        color: Qt.rgba(0.11, 0.105, 0.1, 0.94)
        Row {
            anchors.left: parent.left; anchors.leftMargin: 22
            anchors.bottom: parent.bottom; anchors.bottomMargin: 10
            spacing: 14
            K.Symbol { text: "search"; size: 18 }
            K.TacitText { text: "1"; size: "row" }
        }
        K.TacitText { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 10; text: "09:51"; size: "row" }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 22
            anchors.bottom: parent.bottom; anchors.bottomMargin: 10
            spacing: 8
            K.Symbol { text: "wifi"; size: 18 }
            K.Symbol { text: "battery"; size: 18 }
            K.TacitText { text: "84 %"; size: "row" }
        }
    }

    Item {
        id: window
        x: 100; y: 64; width: 1720; height: 972
        K.WindowGround { anchors.fill: parent }
    }
    Component {
        id: sessionComponent
        Mail.WorkspaceSession { reduceAction: Fixture.reduce; queryRows: Fixture.results }
    }
    Component {
        id: workspaceComponent
        Mail.Workspace { anchors.fill: parent }
    }
    Component {
        id: chooserComponent
        Mail.TimeChooser { heading: "Bring it back"; word: "Choose" }
    }

    TestCase {
        name: "Council"
        when: windowShown
        readonly property var fixedNow: new Date(2026, 11, 3, 9, 51)
        property string out: Qt.application.arguments.find(a => a.startsWith("out="))?.slice(4) ?? ""
        function initTestCase() {
            if ("LANGUAGE" !== "")
                language.select("LANGUAGE");
            const request = new XMLHttpRequest();
            request.open("GET", "file:GRAMMA/frontend/mac-preview/build-local/qml/dusk.json", false);
            request.send();
            K.Kit.live.pal = JSON.parse(request.responseText);
            K.Kit.reducedMotion = true;
        }
        property var state: null
        property var workspace: null
        function init() {
            state = createTemporaryObject(sessionComponent, window);
            workspace = createTemporaryObject(workspaceComponent, window, {controller: state});
            state.data = Fixture.initial("read");
            state.act("select", {id: "mara"});
            wait(300);
        }
        function save(name) {
            wait(250);
            waitForRendering(desktop);
            grabImage(desktop.parent).save("OUTDIR/" + name + ".png");
        }
        function items(root, test, found) {
            found = found ?? [];
            if (test(root)) found.push(root);
            for (const child of root.children ?? []) items(child, test, found);
            return found;
        }
        // The chooser under the conversation's More, where a word that opens it would stand.
        function chooser() {
            const more = findChild(workspace, "messageMore");
            const made = createTemporaryObject(chooserComponent, window);
            made.openAt(more, more.reach, more.height,
                new Date(fixedNow.getFullYear(), fixedNow.getMonth(), fixedNow.getDate() + 1, 8, 0));
            tryVerify(() => made.opened);
            made.now = fixedNow;
            return made;
        }
        function test_chooser() {
            const made = chooser();
            save("01-chooser");
            keyClick("1");
            save("02-chooser-typing");
            keyClick(Qt.Key_Backspace); keyClick("0"); keyClick("2"); keyClick("1"); keyClick("2"); keyClick("2"); keyClick("6");
            made.now = fixedNow;
            keyClick(Qt.Key_Return);
            save("03-chooser-passed");
            made.close();
        }
    }
}
