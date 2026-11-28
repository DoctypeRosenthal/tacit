import QtQuick
import QtTest
import Gramma.Html
import Tacit.Kit as K
import ".." as Mail
import "fixtures/mailbox.js" as Fixture
import "../mail-store.js" as Store

Item {
    id: fixture
    width: 1300
    height: 800

    Mail.WorkspaceSession { id: session; reduceAction: Fixture.reduce; queryRows: Fixture.results }
    Mail.Workspace { id: workspace; anchors.fill: parent; controller: session }

    TestCase {
        name: "LiteHtmlReader"
        when: windowShown

        function openMail(html, bodyParts = null) {
            K.Kit.reducedMotion = true;
            session.act("select", {id: "mara"});
            session.htmlCache.invalidate();
            session.setQuotedHistoryExpanded("studio", false);
            const data = Fixture.initial("read");
            const mail = Store.find(data, "studio");
            mail.history = [];
            mail.files = [{id: "tail", name: "End attachment", kind: "document"}];
            mail.bodyHtml = html;
            mail.bodyParts = bodyParts;
            session.data = data;
            session.act("select", {id: "studio"});
            tryVerify(() => findChild(workspace, "liteHtmlDocument")?.documentHeight > 0);
            return findChild(workspace, "liteHtmlDocument");
        }

        function test_wheelKeepsAxesSeparateAndSmallGesturesGlide() {
            const document = openMail('<div style="width:1600px;height:4800px">Wide and tall</div>');
            const scroll = findChild(workspace, "readingScroll");
            const glide = findChild(workspace, "readingGlide");
            const horizontal = findChild(workspace, "htmlHorizontalViewport");
            tryVerify(() => scroll.contentHeight > scroll.height * 2
                && horizontal.contentWidth > horizontal.width);
            verify(glide.enabled);
            scroll.movementStarted();
            scroll.contentY = 400;
            const start = scroll.contentY;
            const now = Date.now();
            glide.touch(0, Qt.ScrollBegin, now);
            glide.touch(1, Qt.ScrollUpdate, now + 8);
            compare(scroll.contentY, start + 1);
            glide.touch(2, Qt.ScrollUpdate, now + 16);
            compare(scroll.contentY, start + 3);
            glide.touch(0, Qt.ScrollEnd, now + 17);
            tryVerify(() => scroll.contentY > start + 3);
            tryVerify(() => !glide.active);
            const point = document.mapToItem(scroll, 50, 0);
            point.y = Math.max(40, point.y + 40);
            const initialY = scroll.contentY;
            mouseWheel(scroll, point.x, point.y, 0, -120);
            tryVerify(() => scroll.contentY > initialY);
            tryVerify(() => !glide.active && !scroll.moving);
            compare(horizontal.contentX, 0);

            const y = scroll.contentY;
            mouseWheel(scroll, point.x, point.y, -120, 0);
            tryCompare(horizontal, "contentX", 120);
            compare(scroll.contentY, y);
        }

        function test_qmlScrollsAcrossTiles() {
            const document = openMail('<div style="height:43900px;background:#999">Top</div>'
                + '<div style="height:180px;background:#e4008b">Last paragraph</div>');
            const scroll = findChild(workspace, "readingScroll");
            verify(document.documentHeight > 44000);
            const layoutRevision = document.layoutRevision;
            scroll.maximumFlickVelocity = 9000;
            scroll.flickDeceleration = 12000;
            scroll.flick(0, -9000);
            verify(scroll.flicking);
            const deadline = Date.now() + 3000;
            while (scroll.flicking) {
                wait(16);
                verify(Date.now() < deadline);
                const top = Math.max(0, -document.mapToItem(scroll, 0, 0).y);
                if (top > 0) {
                    verify(document.paintedArea.y <= top);
                    verify(document.paintedArea.y + document.paintedArea.height >= top + scroll.height - 1);
                }
            }
            verify(scroll.contentY > 1500);
            scroll.movementStarted();
            for (const offset of [9500, 37000, 16000, scroll.contentHeight - scroll.height]) {
                scroll.contentY = offset;
                tryVerify(() => document.tileCount > 0 && document.tileCount < 24);
                tryVerify(() => document.paintedArea.y <= Math.max(0, -document.mapToItem(scroll, 0, 0).y)
                    && document.paintedArea.y + document.paintedArea.height >= Math.min(document.height,
                        -document.mapToItem(scroll, 0, 0).y + scroll.height) - 1);
            }

            const end = document.mapToItem(scroll, 0, document.height).y;
            const chip = findChild(workspace, "attachment-tail");
            verify(chip && chip.mapToItem(scroll, 0, 0).y - end < 150);
            const point = document.mapToItem(workspace, 70, document.height - 25);
            tryVerify(() => {
                const image = grabImage(workspace);
                const x = Math.round(point.x * workspace.Screen.devicePixelRatio);
                const y = Math.round(point.y * workspace.Screen.devicePixelRatio);
                return image.red(x, y) > 180 && image.green(x, y) < 30 && image.blue(x, y) > 100;
            });
            compare(document.layoutRevision, layoutRevision);
        }

        function test_quoteAndHorizontalScrollStayInBody() {
            const introduction = '<table style="width:1600px;min-width:1600px"><tr><td>Wide introduction</td></tr></table>';
            const quote = '<blockquote style="height:1800px">History</blockquote>';
            const document = openMail(introduction + quote, {html: [
                {kind: "content", content: introduction},
                {kind: "quotedHistory", content: quote}
            ]});
            tryVerify(() => document.documentWidth >= 1600, 5000,
                "Wide document layout: " + document.documentWidth + " × " + document.documentHeight
                + " current intro: " + document.html.includes("Wide introduction"));
            const scroll = findChild(workspace, "readingScroll");
            const rowY = scroll.contentY;
            const height = document.documentHeight;
            const horizontal = findChild(workspace, "htmlHorizontalViewport");
            verify(height < 400);
            const glide = findChild(workspace, "readingGlide");
            const point = horizontal.mapToItem(glide, 45, Math.min(horizontal.height - 1, 35));
            verify(glide.routeHorizontalWheel({x: point.x, y: point.y,
                pixelDelta: {x: -120, y: 0}, angleDelta: {x: 0, y: 0}}));
            compare(horizontal.contentX, 120);
            compare(scroll.contentY, rowY);
            const toggle = findChild(workspace, "quotedHistory-studio");
            verify(toggle.visible);
            toggle.activated();
            tryVerify(() => session.quotedHistoryExpansion.studio === true);
            tryVerify(() => document.html.includes("display:block"));
            tryVerify(() => document.documentHeight >= height + 1750);
            toggle.activated();
            tryVerify(() => !session.quotedHistoryExpansion.studio);
            tryVerify(() => document.html.includes("display:none"));
            tryCompare(document, "documentHeight", height);
        }

        function test_nativeItemEmitsLinkWithoutNavigating() {
            const item = createTemporaryQmlObject('import QtQuick; import Gramma.Html; LiteHtmlItem {'
                + ' z:10; width:300; height:100; layoutWidth:300; viewport:Qt.rect(0,0,300,100);'
                + ' }', fixture);
            item.html = '<body style="margin:0"><a href="https://example.test/">Example Link</a></body>';
            const spy = createTemporaryQmlObject('import QtTest; SignalSpy { signalName: "linkRequested" }', fixture);
            spy.target = item;
            tryVerify(() => item.tileCount > 0);
            mouseClick(item, 10, 9);
            compare(spy.count, 1);
            compare(String(spy.signalArguments[0][0]), "https://example.test/");
        }
    }
}
