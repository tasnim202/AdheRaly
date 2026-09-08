# AdheRa Store Compliance Integration

This integration adds a developer-time release gate. It does **not** run inside the AdheRa app and does not change reminder, database, UI, or offline behavior.

## What is installed

- `tool/adhera_release_preflight.py` — AdheRa-specific release checks.
- `tool/release_compliance.sh` — runs the AdheRa checks and the upstream App Store Compliance Playbook.
- `.github/workflows/app-store-compliance.yml` — optional CI audit when the project is later pushed to GitHub.

The third-party playbook is not vendored into the app. The wrapper keeps it in the user's cache and pins it to reviewed commit:

`ca9c70a5c6e80cd07d187561f7f61acdc7764e83`

Repository: `mjmirza/app-store-compliance`

## Run locally

From the AdheRa project root:

```bash
chmod +x tool/release_compliance.sh
./tool/release_compliance.sh
```

For the upstream full release-readiness report:

```bash
./tool/release_compliance.sh . --full
```

Full mode may create `RELEASE-READINESS-REPORT.md` in the project root.

## Release rule

Do not treat a green code scan as final approval. Store-console items still need manual verification, especially:

- Apple Developer / App Store Connect account and agreements.
- Google Play developer verification and closed-testing requirements when applicable.
- Privacy nutrition labels / Data Safety declarations matching actual runtime behavior.
- Public privacy-policy URL and support URL.
- Health-app declarations and store review notes where applicable.
- Real-device Android and iOS release testing.

## Why AdheRa has extra checks

AdheRa stores health-related reminder data locally. The preflight therefore gives special attention to final package identity, release signing, condition-revealing launcher names, iOS privacy manifests, and cleartext network configuration.

