package backend

import (
	"encoding/base64"
	"encoding/json"
	"net/http"
	"strings"
	"testing"
)

func TestGmailSyncRestoresCachedReplyBody(t *testing.T) {
	store, _, _ := openTest(t)
	m := incoming("gmail:reply")
	m.Mailbox = "Sent"
	m.MessageID, m.InReplyTo = "<reply@example.test>", "<parent@example.test>"
	m.BodyText, m.BodyHTML = "\n\n", ""
	m.Attachments = []Attachment{{Filename: "reply.pdf", MediaType: "application/pdf", Data: []byte("PDF")}}
	if _, err := store.CacheBatch(ctx, "work", Batch{Messages: []Message{m}}); err != nil {
		t.Fatal(err)
	}
	var id string
	if err := store.db.QueryRow("SELECT id FROM messages WHERE remote_id=?", m.RemoteID).Scan(&id); err != nil {
		t.Fatal(err)
	}
	before, err := store.Get(ctx, id)
	if err != nil {
		t.Fatal(err)
	}
	if _, err := store.db.Exec("INSERT INTO metadata VALUES(?,?)", gmailHistoryKey+"work", "100"); err != nil {
		t.Fatal(err)
	}
	requests := 0
	client := gmailClient{http: &http.Client{Transport: gmailTestTransport(func(r *http.Request) (*http.Response, error) {
		if strings.HasSuffix(r.URL.Path, "/history") {
			return gmailTestResponse(200, `{"historyId":"101"}`), nil
		}
		if !strings.HasSuffix(r.URL.Path, "/messages/reply") || r.URL.Query().Get("format") != "raw" {
			t.Fatalf("unexpected Gmail request: %s", r.URL)
		}
		requests++
		raw := "From: Sender <sender@example.test>\r\nMessage-ID: <reply@example.test>\r\n\r\nOK"
		record, _ := json.Marshal(gmailMessage{ID: "reply", InternalDate: "1795869120000",
			Raw: base64.RawURLEncoding.EncodeToString([]byte(raw))})
		return gmailTestResponse(200, string(record)), nil
	})}}
	for _, wantReceived := range []int{1, 0} {
		result, err := store.syncGmail(ctx, Account{ID: "work"}, client, nil)
		if err != nil || result.Received != wantReceived {
			t.Fatalf("sync received %d, error %v", result.Received, err)
		}
	}
	after, err := store.Get(ctx, id)
	if err != nil || after.BodyText != "OK" || after.ConversationID != before.ConversationID ||
		len(after.Attachments) != 1 || after.Attachments[0].ID != before.Attachments[0].ID || requests != 1 {
		t.Fatalf("recovery did not preserve the reply and attachment: %+v, %d requests, %v", after, requests, err)
	}
}
