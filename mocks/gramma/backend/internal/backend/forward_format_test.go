package backend

import (
	"bytes"
	"strings"
	"testing"
	"time"

	"tacit.local/quotedbody"
)

func TestPlainForwardPreservesShortIntroductionAndQuotesOriginal(t *testing.T) {
	body := "OK <&>\r\n\r\n---------- Forwarded message ----------\r\nFrom: Example <sender@example.test>\r\nSubject: Review\r\n\r\nOriginal text"
	parts := quotedbody.SplitText(body)
	if len(parts) != 2 || strings.TrimSpace(parts[0].Content) != "OK <&>" || !strings.HasSuffix(parts[1].Content, "Original text") {
		t.Fatalf("reader split: %#v", parts)
	}
	var wire bytes.Buffer
	m := Message{From: Address{Email: "me@example.test"}, Date: time.Now(), BodyText: body}
	if err := WriteMIME(&wire, m, nil); err != nil {
		t.Fatal(err)
	}
	got, err := ReadMIME(&wire)
	if err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(got.BodyHTML, "OK &lt;&amp;&gt;") ||
		!strings.Contains(got.BodyHTML, `<blockquote type="cite">`) ||
		strings.Contains(got.BodyHTML, "font-family") ||
		!strings.Contains(got.BodyText, "\n> Original text") {
		t.Fatalf("unexpected forward: %q / %q", got.BodyText, got.BodyHTML)
	}
}

func TestRichForwardQuotesOriginalWithoutReplacingFormatting(t *testing.T) {
	m := formatForward(Message{
		BodyText: "OK\n\n---------- Forwarded message ----------\nFrom: sender@example.test\nSubject: Review\n\nOriginal",
		BodyHTML: `<p><strong>OK</strong></p><p></p><p>---------- Forwarded message ----------</p><p>From: sender@example.test</p><p>Subject: Review</p><p><em>Original</em></p>`,
	})
	if !strings.HasPrefix(m.BodyHTML, `<p><strong>OK</strong></p><p></p><blockquote type="cite"><p>----`) ||
		!strings.HasSuffix(m.BodyHTML, "<em>Original</em></p></blockquote>") {
		t.Fatalf("unexpected rich forward: %s", m.BodyHTML)
	}
	if got := formatForward(m); got.BodyHTML != m.BodyHTML || got.BodyText != m.BodyText {
		t.Fatal("formatting a forward again changed its contents")
	}
}
