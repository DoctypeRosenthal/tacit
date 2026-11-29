# gràmma backend

`grammad` is the local Go daemon used by the gràmma frontend. It connects to mail providers, stores mail and drafts in a SQLite cache, and exposes a versioned HTTP/JSON API over a private Unix socket. The API has no TCP listener. Google sign-in uses a temporary loopback callback for the OAuth redirect.

## Run locally

Requires Go 1.23 or newer. Managed accounts use macOS Keychain (build with cgo enabled) or the Linux Secret Service via `secret-tool`.

From this directory:

```sh
go build -o bin/grammad ./cmd/grammad
dev_dir=$(mktemp -d /tmp/gramma-dev.XXXXXX)
./bin/grammad --seed --data-dir "$dev_dir/data" --socket "$dev_dir/mail.sock"
```

Use the printed socket path with `curl --unix-socket PATH http://localhost/v1/health`. Stop the daemon with Ctrl+C. Reuse the data directory to retain the cache. `--seed` loads demo accounts and mail with simulated delivery. Omit it to start an empty profile and connect a real account. `--worker-interval=0` disables automatic outbox polling for deterministic tests.

The standalone daemon defaults to `~/Library/Application Support/tacit/gramma-mock/mail.sqlite` on macOS and `$XDG_DATA_HOME/tacit/gramma-mock/mail.sqlite` on Linux (fallback `~/.local/share`). The socket is `gramma-mock/mail.sock` under `$XDG_RUNTIME_DIR` or the platform user cache directory. Its parent must be private. The daemon locks the socket path and replaces a stale socket only after the connection is refused. Use one daemon per data directory.

The [macOS preview launcher](../frontend/mac-preview/run.sh) builds and runs both the daemon and frontend. It uses `~/Library/Application Support/tacit/gramma-accounts/mail.sqlite` and `gramma-accounts/mail.sock` under `$XDG_RUNTIME_DIR` or `~/Library/Caches`.

## Provider support

Google is the only dedicated provider sign-in. For the manual path, choose **Another provider** and supply the IMAP and SMTP endpoints, username and password or app password. The generic transport is covered by local IMAP/SMTP integration tests. Rows marked **Manual** indicate compatibility through that transport, subject to the provider and account settings, without claiming a live test for each provider.

| Provider | Authentication | Register an app? | Support in gràmma |
| --- | --- | --- | --- |
| Gmail | OAuth 2.0 | Yes | **Integrated** via Google sign-in, Gmail API sync and SMTP with OAuth |
| Outlook / Hotmail | OAuth 2.0 | Yes | **Out of scope**. No Microsoft OAuth integration is planned |
| Microsoft 365 | OAuth 2.0 | Yes | **Out of scope**. No Microsoft OAuth integration is planned |
| Yahoo | OAuth 2.0 or app password | For OAuth | **Manual**, with an app password. Yahoo OAuth is unimplemented |
| AOL | OAuth 2.0 or app password | For OAuth | **Manual**, with an app password. AOL OAuth is unimplemented |
| iCloud | App password | No | **Manual**, with an app-specific password |
| GMX | Password or app password | No | **Manual**, with GMX server suggestions in the setup form |
| WEB.DE | Password or app password | No | **Manual** |
| Fastmail | App password | No | **Manual**, with an app password |
| Posteo | Password | No | **Manual** |
| mailbox.org | Password or app password | No | **Manual** |
| Proton Mail | Proton Mail Bridge | No | **Unverified**. No dedicated integration. Bridge endpoints would need compatible TLS and a certificate trusted by the system |
| Own mail server | Server-dependent | No for password-based setup | **Manual**, if the server meets the requirements below |

The manual connection uses implicit TLS for IMAP with password login. SMTP uses STARTTLS on port 587 or implicit TLS on other ports, with SASL PLAIN authentication inside TLS. A server requiring its own OAuth flow, plaintext, or IMAP STARTTLS falls outside this path. Proton Mail Bridge uses a self-signed certificate and supports both SSL and STARTTLS configurations. gràmma has no Bridge certificate setup flow. [Proton Mail Bridge TLS documentation](https://proton.me/support/bridge-ssl-connection-issue)

Google OAuth uses desktop client credentials. If you bring your own registered client, set `TACIT_GOOGLE_CLIENT_ID` and `TACIT_GOOGLE_CLIENT_SECRET`, or set `TACIT_GOOGLE_CREDENTIALS` to an installed-app credentials JSON whose client ID matches the configured ID. An end user signing into an already configured build does not register a separate app.

## What the backend does

- **Sync and import.** Gmail uses the Gmail API, with history-based incremental sync and label/category handling. Manual accounts use IMAP folder discovery and allow folder-role overrides. Initial import prioritizes the most recent year and exposes progress to the frontend. The older archive can continue importing in the background.
- **Local search and threads.** SQLite FTS5 indexes cached messages. Search covers the local cache, so results can be incomplete while import runs. The backend also exposes conversation history, folder counts, cached address suggestions and QuotedBody parts for replies and quoted history.
- **Sending.** Drafts and outbox jobs persist across restarts. The outbox supports idempotent enqueueing, an optional undo window, and explicit retry for failed or uncertain sends. All real accounts submit over SMTP. Gmail uses OAuth (XOAUTH2) and manual accounts use password authentication. A job interrupted during delivery is marked uncertain because the server may already have accepted it.
- **Attachments and images.** MIME processing extracts attachment and inline-image metadata. Attachment bytes are stored separately in `<database-path>.blobs/` and deduplicated by content hash. The API streams uploads and downloads separately from message JSON. Remote image requests go through the daemon and are governed by its image policy and cache.
- **Optional local draft suggestions.** Configure `--local-agent-model` or `GRAMMA_LOCAL_MODEL` with a local GGUF model and make `llama-cli` available on `PATH`.

The cache is unencrypted. Credentials for managed accounts are stored separately in the OS credential store. Back up the database and its `.blobs` directory together with the daemon stopped. The local socket is protected by OS file permissions. The API rejects browser Origin headers, limits JSON requests to 8 MiB and accepts separate binary attachment uploads up to 256 MiB per file.

## Checks and API examples

```sh
go test ./...
go vet ./...
(cd quotedbody && go test ./...)
```

The Go suite exercises the local socket, cache, outbox, MIME and mock provider connections. See [API.md](API.md) for examples using the demo profile.
