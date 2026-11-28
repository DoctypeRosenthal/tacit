import QtQuick
import QtTest
import Tacit.Kit as K
import ".." as Mail
import "fixtures/mailbox.js" as Fixture
import "../mail-store.js" as Store

Item {
    id: fixture
    width: 1720
    height: 972
    Mail.WorkspaceSession { id: session; reduceAction: Fixture.reduce; queryRows: Fixture.results }
    Mail.Workspace { id: workspace; anchors.fill: parent; controller: session }

    TestCase {
        name: "HtmlVerticalViewport"
        when: windowShown

        function evaluate(browser, script) {
            let done = false;
            let value;
            browser.runJavaScript(script, 1, result => { value = result; done = true; });
            tryVerify(() => done);
            return value;
        }

        function test_longMailStaysAlignedAfterJumpsAndReflow() {
            K.Kit.reducedMotion = true;
            const data = Fixture.initial("read");
            const mail = Store.find(data, "studio");
            mail.history = [];
            mail.files = [{id: "pdf", name: "End attachment", kind: "document"}];
            const content = '<img id="late" alt=""><div style="height:44000px;background:#ddd">Newsletter</div>'
                + '<div id="tail" style="height:80px;background:#e4008b">Last paragraph</div>';
            mail.bodyHtml = content + '<blockquote style="height:8000px">History</blockquote>';
            mail.bodyParts = {html: [
                {kind: "content", content},
                {kind: "quotedHistory", content: '<blockquote style="height:8000px">History</blockquote>'}
            ]};
            session.data = data;
            session.act("select", {id: "studio"});
            const scroll = findChild(workspace, "readingScroll");
            tryVerify(() => findChild(workspace, "mailHtmlBrowser")?.loaded === true);
            const browser = findChild(workspace, "mailHtmlBrowser");
            const surface = findChild(workspace, "htmlSurface-studio");
            const revision = browser.documentRevision;
            verify(surface.height > 44000);
            verify(browser.height <= scroll.height * 3);
            scroll.movementStarted();

            function jump(y) {
                scroll.contentY = y;
                checkAlignment(y);
            }
            function checkAlignment(y) {
                let top, state, paintedTop;
                function aligned() {
                    top = Math.max(0, -surface.mapToItem(scroll, 0, 0).y);
                    state = evaluate(browser,
                        "({start: scrollY, end: scrollY + innerHeight, covers: !!document.elementFromPoint(10, "
                        + (top + 10) + " - scrollY)})");
                    paintedTop = browser.mapToItem(surface, 0, 0).y;
                    return state && state.start <= top + 1
                        && state.end >= Math.min(top + scroll.height, surface.height) - 1 && state.covers
                        && Math.abs(paintedTop - state.start) <= 1;
                }
                const deadline = Date.now() + 5000;
                while (Math.abs(scroll.contentY - y) > 1 || !aligned()) {
                    verify(Date.now() < deadline, JSON.stringify({y, top, paintedTop, state,
                        contentY: scroll.contentY, viewport: scroll.height, document: surface.height,
                        target: browser.desiredScrollY}));
                    wait(16);
                }
            }
            function checkEnd() {
                jump(scroll.contentHeight - scroll.height);
                const dom = evaluate(browser, "document.querySelector('#tail').getBoundingClientRect().bottom");
                const tailEnd = browser.mapToItem(scroll, 0, dom).y;
                const chip = findChild(workspace, "attachment-pdf");
                verify(tailEnd > 0 && tailEnd < scroll.height);
                const point = browser.mapToItem(workspace, 70, dom - 20);
                tryVerify(() => {
                    const image = grabImage(workspace);
                    const px = Math.round(point.x * workspace.Screen.devicePixelRatio);
                    const py = Math.round(point.y * workspace.Screen.devicePixelRatio);
                    return image.red(px, py) > 180 && image.green(px, py) < 30 && image.blue(px, py) > 100;
                }, 5000, "Chromium must paint the last paragraph in the reader");
                verify(chip && chip.mapToItem(scroll, 0, 0).y - tailEnd < 230);
                verify(chip.mapToItem(scroll, 0, 0).y >= tailEnd);
            }

            jump(13000);
            jump(36500);
            jump(5000);
            scroll.maximumFlickVelocity = 9000;
            scroll.flickDeceleration = 12000;
            scroll.flick(0, -9000);
            verify(scroll.flicking);
            const flickDeadline = Date.now() + 3000;
            while (scroll.flicking) {
                verify(Date.now() < flickDeadline, "The reader flick must settle");
                wait(16);
                const top = -surface.mapToItem(scroll, 0, 0).y;
                const paintedTop = browser.mapToItem(surface, 0, 0).y;
                verify(paintedTop <= top + 1 && paintedTop + browser.height >= top + scroll.height - 1,
                    "The browser slice must cover the viewport during a fast flick: "+JSON.stringify({top, paintedTop, target: browser.desiredScrollY, height: browser.height, scrollY: scroll.contentY}));
            }
            verify(scroll.contentY >= 7000);
            jump(36000);
            const originalWidth = fixture.width;
            const originalHeight = fixture.height;
            const originalViewport = scroll.height;
            const originalBrowserWidth = browser.width;
            fixture.width = 1100;
            fixture.height = 760;
            tryVerify(() => scroll.height < originalViewport);
            tryVerify(() => browser.width < originalBrowserWidth);
            tryVerify(() => browser.height <= scroll.height * 3);
            checkAlignment(36000);
            checkEnd();
            jump(36000);
            const smallerViewport = scroll.height;
            fixture.width = originalWidth;
            fixture.height = originalHeight;
            tryVerify(() => scroll.height > smallerViewport);
            tryVerify(() => browser.height <= scroll.height * 3);
            checkAlignment(36000);
            checkEnd();
            const before = surface.height;
            evaluate(browser, "document.getElementById('late').src = 'data:image/svg+xml,' + encodeURIComponent("
                + "'<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"80\" height=\"420\"/>')");
            tryVerify(() => evaluate(browser, "document.getElementById('late').naturalHeight") === 420);
            compare(evaluate(browser, "document.body.scrollHeight") >= before + 400, true);

            tryVerify(() => surface.height >= before + 400);
            checkEnd();
            const grown = surface.height;
            session.setQuotedHistoryExpanded("studio", true);
            tryVerify(() => surface.height >= grown + 8000);
            jump(scroll.contentHeight - scroll.height);
            session.setQuotedHistoryExpanded("studio", false);
            tryVerify(() => Math.abs(surface.height - grown) <= 1);
            tryVerify(() => scroll.contentY <= scroll.contentHeight - scroll.height + 1,
                5000, "Collapsing at the bottom must not leave the reader beyond the end");
            checkEnd();
            compare(browser.documentRevision, revision);
            verify(browser.height <= scroll.height * 3);
        }
    }
}
