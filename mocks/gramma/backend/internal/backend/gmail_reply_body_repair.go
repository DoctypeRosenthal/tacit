package backend

import (
	"bytes"
	"context"
	"encoding/base64"
	"errors"
	"net/http"
	"strings"
)

func (s *Store) repairGmailReplyBodies(ctx context.Context, client gmailClient, account string, result *SyncResult) error {
	key := "gmail:reply-body-repair:1:" + account
	if done, err := s.gmailMetadata(ctx, key); err != nil || done != "" {
		return err
	}
	rows, err := s.db.QueryContext(ctx, `SELECT id, remote_id FROM messages
		WHERE account_id=? AND mailbox='Sent' AND remote_id LIKE 'gmail:%'
		AND length(json_extract(payload,'$.in_reply_to'))>0
		AND json_array_length(payload,'$.attachments')>0
		AND trim(coalesce(json_extract(payload,'$.body_text'),''),char(9,10,13,32))=''
		AND trim(coalesce(json_extract(payload,'$.body_html'),''),char(9,10,13,32))=''`, account)
	if err != nil {
		return err
	}
	type candidate struct{ id, remote string }
	var candidates []candidate
	for rows.Next() {
		var message candidate
		if err := rows.Scan(&message.id, &message.remote); err != nil {
			rows.Close()
			return err
		}
		candidates = append(candidates, message)
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return err
	}

	for _, candidate := range candidates {
		record, err := client.get(ctx, strings.TrimPrefix(candidate.remote, gmailRemotePrefix), "raw")
		if errors.Is(err, gmailHTTPError(http.StatusNotFound)) {
			continue
		}
		if err != nil {
			return err
		}
		raw, err := base64.RawURLEncoding.DecodeString(strings.TrimRight(record.Raw, "="))
		if err != nil {
			continue
		}
		decoded, err := ReadMIME(bytes.NewReader(raw))
		if err != nil || (strings.TrimSpace(decoded.BodyText) == "" && strings.TrimSpace(decoded.BodyHTML) == "") {
			continue
		}
		repaired, err := s.restoreGmailReplyBody(ctx, candidate.id, candidate.remote, decoded)
		if err != nil {
			return err
		}
		if repaired {
			result.Received++
		}
	}
	_, err = s.db.ExecContext(ctx, "INSERT OR REPLACE INTO metadata VALUES(?, '1')", key)
	return err
}

func (s *Store) restoreGmailReplyBody(ctx context.Context, id, remote string, decoded Message) (bool, error) {
	tx, err := s.db.BeginTx(ctx, nil)
	if err != nil {
		return false, err
	}
	defer tx.Rollback()
	cached, err := read(ctx, tx, id)
	if errors.Is(err, ErrNotFound) {
		return false, nil
	}
	if err != nil {
		return false, err
	}
	if cached.Mailbox != "Sent" || cached.RemoteID != remote || cached.MessageID != decoded.MessageID ||
		strings.TrimSpace(cached.BodyText) != "" || strings.TrimSpace(cached.BodyHTML) != "" {
		return false, nil
	}
	cached.BodyText, cached.BodyHTML = decoded.BodyText, decoded.BodyHTML
	// References in the recovered HTML use the decoded inline attachment IDs.
	for _, file := range decoded.Attachments {
		if strings.Contains(decoded.BodyHTML, "cid:"+file.ID) {
			cached.Attachments = append(cached.Attachments, file)
		}
	}
	if err := s.write(ctx, tx, cached); err != nil {
		return false, err
	}
	return true, tx.Commit()
}
