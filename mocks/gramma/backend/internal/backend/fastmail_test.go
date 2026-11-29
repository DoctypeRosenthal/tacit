package backend

import (
	"context"
	"io"
	"net/http"
	"net/http/httptest"
	"net/url"
	"testing"
)

func TestFastmailOAuthUsesRegisteredLoopbackAndJMAPResource(t *testing.T) {
	var registered string
	tokenServer := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if err := r.ParseForm(); err != nil || r.PostForm.Get("client_id") != "native-client" ||
			r.PostForm.Get("resource") != fastmailSession || r.PostForm.Get("redirect_uri") != registered ||
			r.PostForm.Get("code") != "fastmail-code" || r.PostForm.Get("code_verifier") == "" {
			t.Error("incorrect JMAP token exchange")
			w.WriteHeader(http.StatusBadRequest)
			return
		}
		_, _ = io.WriteString(w, `{"access_token":"access","refresh_token":"refresh","expires_in":3600}`)
	}))
	defer tokenServer.Close()

	oauth := fastmailOAuth("")
	oauth.tokenURL = tokenServer.URL
	oauth.register = func(_ context.Context, redirect string) (string, error) {
		registered = redirect
		return "native-client", nil
	}
	tokens, err := oauth.Authorize(context.Background(), func(address string) error {
		u, err := url.Parse(address)
		if err != nil {
			return err
		}
		q := u.Query()
		if u.Host != "api.fastmail.com" || q.Get("resource") != fastmailSession ||
			q.Get("redirect_uri") != registered || q.Get("scope") != fastmailOAuthScope ||
			q.Get("code_challenge_method") != "S256" || q.Get("access_type") != "" {
			t.Error("incorrect Fastmail browser authorization")
		}
		callback := url.Values{"iss": {fastmailIssuer}, "state": {q.Get("state")}, "code": {"fastmail-code"}}
		result, err := http.Get(registered + "?" + callback.Encode())
		if err == nil {
			defer result.Body.Close()
			if result.StatusCode != http.StatusOK {
				t.Errorf("Fastmail callback status = %d", result.StatusCode)
			}
		}
		return err
	})
	if err != nil || tokens.clientID != "native-client" || tokens.RefreshToken != "refresh" {
		t.Fatalf("Fastmail authorization failed: %v", err)
	}
}
