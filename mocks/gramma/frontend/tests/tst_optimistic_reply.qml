import QtQuick
import QtTest
import ".." as Mail
import "../mail-store.js" as Store

TestCase {
    name: "OptimisticReply"

    Component {
        id: sessionComponent
        Mail.WorkspaceSession {}
    }
    Component {
        id: clientComponent
        QtObject {
            property bool enabled: false
            property string restoredJob: ""
            signal draftSaved(string localId, string remoteId)
            signal outboxChanged(var job)
            signal sendRejected(string draftId)
            signal threadPrefetched(int ticket, var messages, bool ok)
            signal threadPrefetchImagesLoaded(int ticket, var messages)
            signal threadMessageLoaded(int revision, var message)
            signal threadLoaded(int revision, var messages, bool ok)
            signal draftsLoaded(int revision, var messages, bool ok)
            signal mailboxFirstPage(int revision, var messages)
            signal mailboxLoaded(int revision, var messages, bool ok)
            signal failed()
            function loadAccounts() {}
            function loadThread(account, conversation, revision) {}
            function loadDrafts(account, revision) {}
            function loadMailboxCounts(revision) {}
            function imagePolicy(id, policy, revision) {}
            function saveDraft(localId, remoteId, draft) {}
            function sendDraft(id, undoSeconds) {}
            function undoSend(id) { restoredJob = id; }
        }
    }

    function test_replyImmediatelyLeavesEditorAndReturnsOnFailure() {
        const session = createTemporaryObject(sessionComponent, this);
        const client = createTemporaryObject(clientComponent, this);
        session.mailboxClient = client;
        const message = Object.assign(Store.message("original", "Sender", "Subject",
            "Hello", "Work", "Today", "12:00", false), {
            backendAccount: "work", backendConversation: "thread"
        });
        const data = Store.upsertMessages(Store.emptyMailbox(), [message]);
        data.ui.selected = message.id;
        session.data = data;
        session.reply("Reply", false, message.id);
        const id = session.draft.id;
        session.act("send", {body: "Retain this reply.", to: "sender@example.test"});

        compare(session.ui.view, "read");
        compare(session.optimisticReplies[id].draft.body, "Retain this reply.");
        verify(session.hasPending);
        client.draftSaved(id, "saved-reply");
        client.outboxChanged({id: "job", message_id: "saved-reply", state: "failed"});
        compare(client.restoredJob, "job");
        client.outboxChanged({id: "job", message_id: "saved-reply", state: "cancelled"});

        compare(session.ui.view, "draft");
        compare(session.draft.id, id);
        compare(session.draft.body, "Retain this reply.");
        compare(session.ui.notice, "Message delivery failed. Draft restored.");
        compare(Object.keys(session.optimisticReplies).length, 0);
    }
}
