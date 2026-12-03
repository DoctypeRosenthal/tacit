package backend

import "fmt"

// baseSchemaVersion is the oldest database layout grammad knows. A cache with an older or unknown layout is not
// converted: grammad refuses it, and deleting it lets grammad build a new one and import the mail again.
const baseSchemaVersion = 6

// migrations are the steps from the base layout to the current one, in order; each raises the layout by one. A new
// cache takes the same steps. Before release they are folded into the base schema.
var migrations = []string{
	// 7: the header fields each mail arrived with, read only when someone asks to see them.
	`CREATE TABLE message_headers(id TEXT PRIMARY KEY REFERENCES messages(id) ON DELETE CASCADE,fields BLOB NOT NULL);`,
}

// schemaVersion is the layout after every migration.
var schemaVersion = baseSchemaVersion + len(migrations)

const coreSchema = `
	CREATE TABLE accounts(id TEXT PRIMARY KEY,name TEXT NOT NULL,email TEXT NOT NULL,provider TEXT NOT NULL);
	CREATE TABLE metadata(key TEXT PRIMARY KEY,value TEXT NOT NULL);
	CREATE TABLE messages(id TEXT PRIMARY KEY,account_id TEXT NOT NULL REFERENCES accounts(id),remote_id TEXT,conversation_id TEXT NOT NULL,mailbox TEXT NOT NULL,date TEXT NOT NULL,payload BLOB NOT NULL,search_text TEXT NOT NULL,UNIQUE(account_id,remote_id));
	CREATE INDEX conversation_idx ON messages(account_id,conversation_id,date);
	CREATE INDEX mailbox_idx ON messages(account_id,mailbox,date);
	CREATE VIRTUAL TABLE search USING fts5(message_id UNINDEXED,content,tokenize='unicode61 remove_diacritics 2');
	CREATE TABLE cursors(account_id TEXT PRIMARY KEY REFERENCES accounts(id),cursor TEXT NOT NULL);
	CREATE TABLE outbox(id TEXT PRIMARY KEY,message_id TEXT NOT NULL REFERENCES messages(id),idempotency_key TEXT NOT NULL UNIQUE,state TEXT NOT NULL,attempts INTEGER NOT NULL DEFAULT 0,last_error TEXT NOT NULL DEFAULT '',payload BLOB NOT NULL,undo_until INTEGER NOT NULL DEFAULT 0);
	CREATE TABLE attachments(id TEXT PRIMARY KEY,account_id TEXT NOT NULL REFERENCES accounts(id),filename TEXT NOT NULL,media_type TEXT NOT NULL,size INTEGER NOT NULL CHECK(size>=0),digest TEXT NOT NULL);
	CREATE INDEX attachments_account_idx ON attachments(account_id);
	CREATE TABLE mock_incoming(seq INTEGER PRIMARY KEY AUTOINCREMENT,account_id TEXT NOT NULL REFERENCES accounts(id),payload BLOB NOT NULL);
	CREATE TABLE mock_sent(idempotency_key TEXT PRIMARY KEY,payload BLOB NOT NULL,receipt BLOB NOT NULL);
	CREATE TABLE mock_failures(account_id TEXT PRIMARY KEY REFERENCES accounts(id),pending INTEGER NOT NULL);`

func (s *Store) init() error {
	if _, e := s.db.Exec(`PRAGMA foreign_keys=ON; PRAGMA busy_timeout=5000; PRAGMA journal_mode=WAL;`); e != nil {
		return e
	}
	var v int
	if e := s.db.QueryRow(`PRAGMA user_version`).Scan(&v); e != nil {
		return e
	}
	if v == schemaVersion {
		return nil
	}
	if v != 0 && (v < baseSchemaVersion || v > schemaVersion) {
		return fmt.Errorf("the mail cache %s has layout %d, this grammad needs %d: delete it to build a new one", s.path, v, schemaVersion)
	}
	tx, e := s.db.Begin()
	if e != nil {
		return e
	}
	defer tx.Rollback()
	if v == 0 {
		if _, e = tx.Exec(coreSchema + listViewSchema + addressSchema + remoteImageSchema + attachmentSearchSchema); e != nil {
			return e
		}
		v = baseSchemaVersion
	}
	for ; v < schemaVersion; v++ {
		if _, e = tx.Exec(migrations[v-baseSchemaVersion]); e != nil {
			return e
		}
	}
	if _, e = tx.Exec(fmt.Sprintf("PRAGMA user_version=%d", schemaVersion)); e != nil {
		return e
	}
	return tx.Commit()
}
