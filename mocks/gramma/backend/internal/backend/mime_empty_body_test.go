package backend

import (
	"strings"
	"testing"
)

func TestMIMEEmptyPartDoesNotReplaceBody(t *testing.T) {
	raw := "From: Sender <sender@example.test>\r\n" +
		"Content-Type: multipart/mixed; boundary=reply\r\n\r\n" +
		"--reply\r\nContent-Type: text/plain\r\n\r\nOK\r\n" +
		"--reply\r\nContent-Type: text/plain\r\n\r\n\r\n\r\n" +
		"--reply\r\nContent-Type: application/pdf\r\n" +
		"Content-Disposition: attachment; filename=reply.pdf\r\n\r\nPDF\r\n--reply--\r\n"
	msg, err := ReadMIME(strings.NewReader(raw))
	if err != nil {
		t.Fatal(err)
	}
	if msg.BodyText != "OK" || len(msg.Attachments) != 1 {
		t.Fatalf("decoded body %q with %d attachments", msg.BodyText, len(msg.Attachments))
	}
}
