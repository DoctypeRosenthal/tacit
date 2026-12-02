@AGENTS.md

# Arbeitsregeln für gràmma

- Direkt in den Dateien arbeiten. Nie committen oder pushen.
- Nach jeder Änderung die betroffenen Checks aus AGENTS.md laufen lassen. Kein Test darf failen.
- Tests nur nach Rückfrage ändern oder löschen: vorher kurz zusammenfassen, was geändert/gelöscht werden muss und warum.
- Antworten auf Deutsch, direkt und knapp. Code, Kommentare und UI-Texte auf Englisch (britisch), wie im Repo.
- Ziel: ein natives Mailprogramm für TacitOS, das sich nahtlos ins OS einbettet und mehr Freude macht als Gmail oder Apple Mail.

## Wo was steht

- Designregeln des OS: `../../CONTRIBUTING.md` (Design rules), `../../AGENTS.md` (Code- und Shell-Regeln)
- Kit: `../../../tacit-kit` — App-Regeln in `docs/agents.md`, Tokens in `generated/tables.md`, Spezifikation jeder Komponente im ersten Kommentar von `qml/Tacit/Kit/<Part>.qml`
- Design-Guide: https://design.tacitos.co (vor allem Principles, Writing, Asking, Motion)
- Architektur: `ARCHITECTURE.md`, `frontend/FRONTEND.md`, `backend/README.md`, `backend/API.md`, `tests/QUERY_TEST_COVERAGE.md`
- Mac-Entwicklung: `frontend/mac-preview/run.sh` baut grammad und die Vorschau und startet beides

## Kernregeln aus Kit und Design-Guide (Kurzfassung)

- Dark only. Farben, Größen, Radien, Motion nur aus `Kit.tokens`; nie Farbwerte von Hand. Text wird über Ink (`inkMain/Sec/Meta/Faint`) leiser, nie über Opacity.
- Accent markiert Ort, sichere Hauptaktion, Fokus; nie Text. Riskantes mit `risk` + Warnsymbol, zuletzt.
- Keine Dialoge: Umkehrbares sofort tun und Undo in einer `Notice` anbieten; Unumkehrbares bestätigt sich selbst (`confirm` auf Slab/WordAction).
- Aktionen sind Wörter, Symbole für Arten und Orte. Sentence case, keine Ausrufezeichen, kein „OK“, jede Tatsache nur einmal.
- Nichts öffnet sich unter einem vorbeiziehenden Zeiger. Große Dinge landen und stehen (arrive 300 ms, leave 200 ms); Tastaturauswahl springt.
- Jede Zeigeraktion hat eine Taste; Fokusring erst nach Tastendruck. Motion über `Kit.ms(...)`, damit reduced motion greift.

## Stand und offene Auffälligkeiten (Onboarding 2026-12-02)

- Baseline: node-Tests 9/9 grün. Go-, QML- und Integrationstests wurden noch nicht auf diesem Mac geprüft: zuerst alle Checks laufen lassen und die Ausgangslage festhalten.
- `README.md` beschreibt noch den reinen Design-Mock („nothing sends mail“) — veraltet.
- `backend/API.md` fehlen viele Routen (OAuth, Ordner, Image-Policy/-Consent, Counts, Conversation-Trash + Undo, Agent-Draft, Address-Suggestions, `sync/wait`, `sync/import`, Reconnect/Disconnect).
- `go.mod` verlangt Go 1.27.4, `backend/README.md` sagt „Go 1.23 or newer“.
- `frontend/kit-style/reference.patch` ändert Slab nur in der Mac-Vorschau; auf Tacit (installiertes Kit) sieht die App ohne Patch anders aus. Klären, ob das ins Kit gehört oder entfallen soll.
- Anhänge über `QtQuick.Dialogs.FileDialog`: auf Tacit soll die Auswahl über das Portal in Tacits eigenem Files (Pinax) landen.
- `client_secret_*.json` im gramma-Ordner und `backend/.env`: sicherstellen, dass beide gitignored sind und nie in Logs oder Fixtures landen.
- Die nächsten Aufgaben (die letzten ~10 %) gibt Lorenz vor.
