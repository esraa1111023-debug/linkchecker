# SafeLinkAI — Link Checker

Flutter Android app that unshortens a link, follows every redirect, reads the
final page's title/description, and rates it safe / suspicious / dangerous with
an offline rule engine (no API key needed). If a Gemini key is available, the AI
refines the result. Arabic and English.

## Layout

```
app/                 Flutter project
  lib/services/      url_inspector_service.dart (redirects + heuristics)
                     gemini_ai_service.dart     (Gemini REST call)
.github/workflows/   build.yml — builds the APK on every push
```

## Gemini API key

The key is **not** in this repository. It is injected at build time:

1. GitHub repo → Settings → Secrets and variables → Actions → New repository secret
2. Name: `GEMINI_API_KEY`, value: the key
3. Push, or run the workflow by hand (Actions → Build SafeLinkAI APK → Run workflow)
4. Download the APK from the run's **SafeLinkAI-release** artifact
   (`app-arm64-v8a-release.apk` for almost every modern phone)

Local build:

```
cd app
flutter build apk --release --dart-define=GEMINI_API_KEY=YOUR_KEY
```

A user can still enter their own key in Settings; it overrides the built-in one.

> Security note: a key compiled into an APK can be extracted by anyone who has
> the APK. Restrict the key in Google AI Studio / Cloud Console (Android app
> restriction + Generative Language API only + quota). For a public release,
> put the key behind a small server proxy instead.
