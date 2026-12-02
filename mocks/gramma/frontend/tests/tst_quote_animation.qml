import QtQuick
import QtTest
import Tacit.Kit as K
import ".." as Mail
import "fixtures/mailbox.js" as Fixture
import "../mail-store.js" as Store

Item {
    width: 1720; height: 972
    Mail.WorkspaceSession { id: session; reduceAction: Fixture.reduce; queryRows: Fixture.results }
    Mail.Workspace { id: workspace; anchors.fill: parent; controller: session }
    Mail.MessageBody {
        id: resizingBody
        width: 400
        expanded: false
        Rectangle { id: lateContent; width: 400; height: 200 }
    }
    Item { id: cacheProbeOwner; width: 600; height: 500 }
    TestCase {
        name: "QuoteAnimation"
        when: windowShown
        function test_closedMailRetainsRenderedContentBeyondCacheCapacity() {
            K.Kit.reducedMotion = true;
            session.htmlCache.invalidate();
            const data = Fixture.initial("read");
            Store.find(data, "studio").bodyHtml = "<p>Retained HTML message</p>";
            session.data = data;
            session.act("select", {id: "studio"});
            const surface = findChild(workspace, "htmlSurface-studio");
            tryVerify(() => surface.item?.displayReady === true);
            const lease = surface.lease, document = surface.item;
            mouseClick(findChild(workspace, "messageHeader-studio"));
            tryCompare(findChild(workspace, "messageBody-studio"), "height", 0);
            compare(surface.lease, lease);
            compare(surface.item, document);
            compare(lease.owner, surface);
            for (let i = 0; i < 4; ++i) {
                const other = session.htmlCache.acquire("cache-pressure-" + i,
                    {html: "<p>Other mail</p>"}, cacheProbeOwner);
                session.htmlCache.release(other, cacheProbeOwner);
            }
            compare(surface.lease, lease);
            verify(session.htmlCache.slots.includes(lease));
            mouseClick(findChild(workspace, "messageHeader-studio"));
            compare(surface.item, document);
            verify(document.displayReady);
        }

        function test_quoteDoesNotAnimateItsOuterMailTwice_data() {
            return [{tag: "text", html: false}, {tag: "HTML", html: true}];
        }
        function test_quoteDoesNotAnimateItsOuterMailTwice(row) {
            K.Kit.reducedMotion = true;
            session.htmlCache.invalidate();
            session.readingState.quotedHistoryExpansion = ({});
            const data = Fixture.initial("read");
            const mail = Store.find(data, "studio");
            mail.history = []; mail.files = [];
            const quote = "Quoted paragraph.\n".repeat(30);
            const htmlQuote = "<blockquote>" + "<p>Quoted paragraph.</p>".repeat(30) + "</blockquote>";
            mail.body = "Introduction\n" + quote;
            mail.bodyHtml = row.html ? "<p>Introduction</p>" + htmlQuote : "";
            mail.bodyParts = {text: [{kind: "content", content: "Introduction"},
                {kind: "quotedHistory", content: quote}]};
            if (row.html) mail.bodyParts.html = [{kind: "content", content: "<p>Introduction</p>"},
                {kind: "quotedHistory", content: htmlQuote}];
            session.messageExpansion = ({studio: false});
            session.data = data;
            session.act("select", {id: "studio"});
            K.Kit.reducedMotion = false;
            mouseClick(findChild(workspace, "messageHeader-studio"));
            const body = findChild(workspace, "messageBody-studio");
            tryVerify(() => body.height > 0);
            wait(K.Kit.ms(K.Kit.motion("arriveSmall").ms) + 100);
            const toggle = findChild(workspace, "quotedHistory-studio");
            for (let direction = 0; direction < 2; ++direction) {
                mouseClick(toggle);
                for (let elapsed = 0; elapsed < 400; elapsed += 16) {
                    wait(16);
                    verify(Math.abs(body.height - body.expandedHeight) < 0.1,
                        "Outer mail must follow the quote directly without a second animation");
                }
            }
            K.Kit.reducedMotion = true;
        }

        function test_uncachedHtmlOpensWithItsCompleteLayout() {
            K.Kit.reducedMotion = true;
            session.htmlCache.invalidate();
            session.messageExpansion = ({studio: false});
            const data = Fixture.initial("read");
            const mail = Store.find(data, "studio");
            mail.bodyHtml = "<p>Message introduction</p>" + "<p>Full message and signature.</p>".repeat(20);
            session.data = data;
            session.act("select", {id: "studio"});
            const header = findChild(workspace, "messageHeader-studio");
            const body = findChild(workspace, "messageBody-studio");
            const surface = findChild(workspace, "htmlSurface-studio");
            waitForRendering(header);
            compare(body.height, 0);
            K.Kit.reducedMotion = false;
            mouseClick(header);
            tryVerify(() => body.height > 0);
            verify(surface.item?.displayReady === true,
                "The full HTML layout must be ready before opening starts");
            const target = body.expandedHeight;
            const duration = K.Kit.ms(K.Kit.motion("arriveSmall").ms);
            for (let elapsed = 0; elapsed < duration + 100; elapsed += 16) {
                wait(16);
                compare(body.expandedHeight, target);
            }
            compare(body.height, target);
            K.Kit.reducedMotion = true;
        }

        function test_messageHeaderAndBodyFinishTogether() {
            K.Kit.reducedMotion = true;
            const data = Fixture.initial("read");
            const mail = Store.find(data, "studio");
            mail.body = "Message text.\n".repeat(12);
            mail.bodyHtml = "";
            session.data = data;
            session.act("select", {id: "studio"});
            const header = findChild(workspace, "messageHeader-studio");
            const body = findChild(workspace, "messageBody-studio");
            waitForRendering(header);
            const openHeader = header.height, openBody = body.height;
            verify(openBody > 0);
            mouseClick(header);
            tryCompare(body, "height", 0);
            const closedHeader = header.height;
            K.Kit.reducedMotion = false;
            mouseClick(header);
            const duration = K.Kit.ms(K.Kit.motion("arriveSmall").ms);
            for (let elapsed = 0; elapsed < duration + 100; elapsed += 16) {
                wait(16);
                const expected = closedHeader + body.height / openBody * (openHeader - closedHeader);
                verify(Math.abs(header.height - expected) < 0.1,
                    "Header and body must share the same progress through the final frame");
            }
            compare(body.height, openBody);
            compare(header.height, openHeader);
            K.Kit.reducedMotion = true;
        }

        function test_expansionFollowsLateLayoutWithoutFinalJump() {
            K.Kit.reducedMotion = true;
            resizingBody.expanded = false;
            lateContent.height = 200;
            wait(20);
            K.Kit.reducedMotion = false;
            resizingBody.expanded = true;
            tryVerify(() => resizingBody.height > 0 && resizingBody.height < 200);
            lateContent.height = 600;
            let previous = resizingBody.height;
            const duration = K.Kit.ms(K.Kit.motion("arriveSmall").ms);
            for (let elapsed = 0; elapsed < duration + 200; elapsed += 16) {
                wait(16);
                verify(resizingBody.height >= previous, "Opening must remain monotonic");
                if (elapsed >= duration * 0.6)
                    verify(resizingBody.height - previous < 100, "Late layout must not snap at completion");
                previous = resizingBody.height;
            }
            compare(resizingBody.height, 600);
            K.Kit.reducedMotion = true;
            resizingBody.expanded = false;
        }
        function test_bothDirectionsKeepButtonAndDocument_data() {
            return [{tag:"text",html:false},{tag:"html",html:true}];
        }
        function test_bothDirectionsKeepButtonAndDocument(row) {
            K.Kit.reducedMotion = true;
            session.htmlCache.invalidate();
            session.readingState.quotedHistoryExpansion = ({});
            const data = Fixture.initial("read");
            const mail = Store.find(data,"studio");
            mail.history=[];mail.files=[];
            const quote = "> Cited text\n".repeat(30);
            const quoteHTML = "<blockquote>"+"<p>Cited text</p>".repeat(30)+"</blockquote>";
            mail.body="New content\n\n"+quote;
            mail.bodyHtml=row.html ? "<p>New content</p>"+quoteHTML : "";
            mail.bodyParts={text:[{kind:"content",content:"New content\n\n"},{kind:"quotedHistory",content:quote}]};
            if(row.html)mail.bodyParts.html=[{kind:"content",content:"<p>New content</p>"},{kind:"quotedHistory",content:quoteHTML}];
            session.data=data;session.act("select",{id:"studio"});
            if(row.html)tryVerify(()=>findChild(workspace,"liteHtmlDocument")?.layoutRevision > 0);
            const button=findChild(workspace,"quotedHistory-studio");
            const body=findChild(workspace,"messageBody-studio");
            const surface=row.html?findChild(workspace,"htmlSurface-studio"):null;
            const browser=row.html?findChild(workspace,"liteHtmlDocument"):null;
            waitForRendering(button);
            const position=button.mapToItem(workspace,0,0);
            const closed=body.height;
            K.Kit.reducedMotion=false;
            mouseClick(button);
            tryVerify(()=>body.height>closed+1);
            const duringOpen=body.height;
            tryVerify(()=>body.height>duringOpen+10);
            if(row.html)tryVerify(()=>!surface.item.quotedHistoryAnimating);
            wait(K.Kit.ms(K.Kit.motion("arriveSmall").ms));
            const opened=body.height;
            compare(button.mapToItem(workspace,0,0),position);
            mouseClick(button);
            tryVerify(()=>body.height<opened-1&&body.height>closed+1);
            tryCompare(body,"height",closed);
            compare(button.mapToItem(workspace,0,0),position);
            // Reversing an in-flight opening must still settle fully closed.
            mouseClick(button);
            tryVerify(()=>body.height>closed+1);
            mouseClick(button);
            tryCompare(body,"height",closed);
            compare(button.mapToItem(workspace,0,0),position);
            if(row.html) compare(findChild(surface.item,"liteHtmlDocument"),browser);
            K.Kit.reducedMotion=true;
        }
    }
}
