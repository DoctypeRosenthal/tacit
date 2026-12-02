package backend

import (
	"archive/zip"
	"bytes"
	"testing"
	"time"
)

func TestSearchIndexesAttachmentContents(t *testing.T) {
	store, _, _ := openTest(t)
	var doc bytes.Buffer
	archive := zip.NewWriter(&doc)
	entry, err := archive.Create("word/document.xml")
	if err != nil {
		t.Fatal(err)
	}
	if _, err := entry.Write([]byte(`<w:document xmlns:w="urn:word"><w:body><w:p><w:r><w:t>Vertragskennzeichen Orangenfalter</w:t></w:r></w:p></w:body></w:document>`)); err != nil {
		t.Fatal(err)
	}
	if err := archive.Close(); err != nil {
		t.Fatal(err)
	}
	message := Message{RemoteID: "attachment-contents-search", From: Address{Email: "billing@example.test"},
		Mailbox: "Archive", Subject: "Documents", Date: time.Date(2018, 1, 1, 0, 0, 0, 0, time.UTC),
		Attachments: []Attachment{
			{Filename: "notes.txt", MediaType: "text/plain", Data: []byte("Nebenkostenabrechnung Rückzahlung")},
			{Filename: "contract.docx", Data: doc.Bytes()},
		}}
	if _, err := store.CacheBatch(ctx, "work", Batch{Messages: []Message{message}}); err != nil {
		t.Fatal(err)
	}
	// Simulate opening a database created before attachment indexing existed.
	store.attachmentSearchCancel()
	<-store.attachmentSearchDone
	if _, err := store.db.Exec(`DROP TRIGGER attachment_search_delete;
		DROP TRIGGER attachment_search_enqueue;
		DROP TRIGGER message_search_attachments_insert;
		DROP TRIGGER message_search_attachments_update;
		DROP TABLE attachment_search;
		DROP TABLE attachment_search_pending;
		DROP TABLE message_search_attachments;
		DROP TABLE attachment_search_generation;`); err != nil {
		t.Fatal(err)
	}
	if err := store.Close(); err != nil {
		t.Fatal(err)
	}
	reopened, err := Open(store.path)
	if err != nil {
		t.Fatal(err)
	}
	defer reopened.Close()
	for _, term := range []string{"ruckzahlung", "Orangenfalter"} {
		deadline := time.Now().Add(5 * time.Second)
		for {
			page, err := reopened.ListView(ctx, ViewQuery{Query: Query{Search: term}, Filter: "With attachments"})
			if err != nil {
				t.Fatal(err)
			}
			if len(page.Messages) == 1 && page.Messages[0].RemoteID == message.RemoteID {
				break
			}
			if time.Now().After(deadline) {
				t.Fatalf("attachment text %q not found: %d matches", term, len(page.Messages))
			}
			time.Sleep(20 * time.Millisecond)
		}
	}
}
