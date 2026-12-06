# SafeLink (مدقق الروابط) — Short Link Checker

**مدقق الروابط المختصرة، توسيع الرابط عبر خادم تجريبي وعرض وجهته قبل فتحه.**

An Android app and a small test server that expand a short link, follow every
redirect, and show where the link really goes and whether it is safe — **before**
the user opens it. Arabic and English.

**No AI model and no API keys.** Every verdict comes from fixed, explainable
rules plus the free OpenPhish list of known phishing pages. Nothing needs to be
configured to build or run it.

---

Guides: `docs/SafeLink-Guide.pdf` (English, full), `docs/SafeLink-Short-Guide.pdf`
(English, 2 pages), `docs/شرح-التطبيق.pdf` and `docs/شرح-مختصر.pdf` (Arabic).

## Quick start (for testing)

### 1. Install the app

Download **`SafeLink.apk`** from the repository's
[Releases → latest](../../releases/tag/latest) page and install it on any Android
phone (allow "install from unknown sources" when asked).

Or build it yourself — see [Building the app](#building-the-app).

### 2. Check a link

Paste a link (with or without `https://`) and tap **Scan**. Example links:

| Link | Expected result | Why |
|---|---|---|
| `https://www.youtube.com/watch?v=dQw4w9WgXcQ` | Safe | Official YouTube domain |
| `https://google.com@example.com/login/verify-account.apk` | Dangerous | Real host hidden behind `google.com@`, lure words, `.apk` download |
| `https://paypal-login.github.io/` | Dangerous | Uses the PayPal name on a free hosting site |
| any URL from <https://openphish.com/feed.txt> | Dangerous | Listed as a live phishing page |

### 3. (Optional) Use the test server

By default the phone expands and checks the link itself. To have the **server**
do it instead, so the phone never contacts the link at all:

```bash
cd server
dart pub get
dart run bin/server.dart          # or: PORT=9000 dart run bin/server.dart
```

It prints the addresses to use, e.g.

```
Link checker server on http://0.0.0.0:8080
  phone on the same Wi-Fi: http://192.168.1.10:8080
OpenPhish feed: 300 URLs loaded
```

- In a browser: open `http://localhost:8080` for a small test page.
- In the app: **Settings → Test Server**, enter `http://192.168.1.10:8080`, Save.
  The phone and the computer must be on the same Wi-Fi.
- From the command line:
  `curl "http://localhost:8080/api/check?url=bit.ly/example&lang=en"`

Docker alternative (from the repository root):

```bash
docker build -f server/Dockerfile -t linkcheck-server .
docker run -p 8080:8080 linkcheck-server
```

---

## How it works

```
 phone (app)                      test server (optional)
 ───────────                      ──────────────────────
 user pastes link ──────────────► GET /api/check?url=...
                                    │
             (or the same steps     ├─ 1. follow redirects one hop at a time
              run on the phone      │     (max 10, records each status code)
              when no server is     ├─ 2. read title / description of the
              set)                  │     final page (first 64 KB only)
                                    ├─ 3. look up every URL of the chain in
                                    │     the OpenPhish feed
                                    └─ 4. apply the offline rules → score
 result screen ◄─────────────────── JSON: status, final URL, chain, reasons
```

The link-checking logic lives once, in `core/`, and is used by both the app and
the server, so they always give the same answer.

### Detection rules

Each rule that matches adds points to a risk score (capped at 100), and its
reason is shown to the user. **0–14 = Safe, 15–44 = Suspicious, 45+ = Dangerous.**
An official domain of a known brand (Google, PayPal, Microsoft, …) takes 25
points off.

| Rule | Points | Example |
|---|---|---|
| Exact URL is in the OpenPhish phishing feed | 100 | a live phishing page |
| Brand name or typo of it on a non-official domain | 45 | `paypa1.com`, `paypal-secure.xyz` |
| Raw IP address instead of a domain | 40 | `http://192.168.1.5/login` |
| Points to a private / internal address (not opened) | 30 | `http://127.0.0.1/`, `http://169.254.169.254/` |
| Real host hidden with `user@host` | 40 | `https://google.com@evil.example` |
| Downloads an executable / installer | 35 | `.apk .exe .msi .bat .js .jar …` |
| Same host as other reported phishing pages | 35 | |
| Punycode look-alike characters | 30 | `xn--pypal-4ve.com` |
| Page title names a brand the domain does not belong to | 30 | title "PayPal Login" on `random.site` |
| Lure words in the URL (2+ / 1) | 20 / 10 | `login verify account wallet gift …` |
| Passes through 2+ link shorteners | 20 | `bit.ly → tinyurl → …` |
| Not HTTPS | 15 | `http://` |
| Abused top-level domain | 15 | `.tk .xyz .top .zip .click …` |
| Another link embedded in the URL (open redirect) | 15 | `?redirect=https://…` |
| Downloads an archive | 15 | `.zip .rar .7z` |
| Many redirects or domains in the chain | 12 | more than 4 hops |
| Free hosting / tunnel service | 12 | `*.github.io`, `*.ngrok.io`, `*.web.app` |
| Many subdomains | 10 | `a.b.c.d.example.com` |
| Auto-generated looking domain | 8 | `my-secure-login-123.com` |
| Very long URL | 5 | > 150 characters |
| Link could not be opened | 10 | site down, domain deleted, blocked |
| Destination returns an error | 5 | 404, 500 |

Typos are found with edit distance (Levenshtein ≤ 1–2) and digit swaps
(`0→o`, `1→l`, `3→e`, `5→s`, `rn→m`, `vv→w`).

The app also predicts the **type of page** (login, payment, file download,
video, form, product, social post, article, home page) from the URL path,
content type and page title.

### Safety of the checker itself

- **No SSRF:** before every hop the host is resolved, and if it is a loopback,
  private, link-local or other non-public address (`127.0.0.1`, `localhost`,
  `10.x`, `192.168.x`, `169.254.169.254`, `::1`, …) it is **not opened**. So
  nobody can use the test server to reach services on its own network.
- **Dead links still get a verdict:** if a site is down or its domain no longer
  exists, the chain stops there and the rules judge the address itself.
- Only `http://` and `https://` links are accepted; redirects to other schemes
  are not followed.
- At most 10 redirects, 10 s per request, and only the first 64 KB of a page is
  read.

### Limits

- Rules catch the common tricks; a brand-new phishing site on an ordinary-looking
  `.com` with no lure words may still rate Safe until it appears in the feed.
- Some sites block automated requests; the app then shows the chain up to the
  block and rates what it can see.
- OpenPhish's free feed covers recent, active phishing only, and is refreshed
  every 6 hours by the app/server.
- Redirects done with JavaScript or `<meta refresh>` are not followed; only
  HTTP redirects (301/302/303/307/308).
- The private-address check resolves the name, then connects; a DNS server
  that answers differently the second time (DNS rebinding) is not handled.

---

## Repository layout

```
core/      Pure Dart package: redirect inspector, phishing feed, rules, models
  lib/src/inspector.dart   follow redirects, read page metadata
  lib/src/phish_feed.dart  OpenPhish feed download + lookup
  lib/src/analyzer.dart    the detection rules above
  lib/src/scanner.dart     runs all of the above for one link
  test/                    rule, SSRF and dead-link tests
server/    Test server (Dart + shelf), uses core/
  bin/server.dart          HTTP API + test web page
  Dockerfile
app/       Flutter Android app, uses core/
  lib/screens/             home, result, history, settings
  lib/services/            server client, local storage
.github/workflows/build.yml  tests everything, builds the APK, publishes it
```

## Building the app

Requirements: Flutter **3.41.4** (the Android project's Gradle version is set for
this release) and Android SDK / Java 17.

```bash
cd app
flutter pub get
flutter build apk --release
# → app/build/app/outputs/flutter-apk/app-release.apk
```

No keys, `.env` files or secrets are needed.

GitHub Actions does the same on every push to `main`: it runs all tests
(`core`, `server`, `app`), builds the APK and publishes it under
**Releases → latest**.

## Running the tests

```bash
(cd core   && dart pub get    && dart test)
(cd server && dart pub get    && dart test)
(cd app    && flutter pub get && flutter test)
```
