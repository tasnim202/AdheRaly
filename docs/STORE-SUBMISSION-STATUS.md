# AdheRa Store Submission Status

Run:

```bash
tool/release_review.sh .
```

This performs:
1. strict critical code gate;
2. AdheRa High/Medium triage;
3. iOS privacy dependency audit.

## Current release tasks

- Verify every iOS Flutter plugin/SDK that uses Required-Reason APIs ships its own valid privacy manifest and reason codes.
- In App Store Connect, keep App Privacy answers aligned with actual runtime collection. Local-only/on-device data is not treated as collected by Apple.
- Complete App Store Connect age rating.
- Complete Google Play Data Safety.
- Publish AdheRa through the Google Play account type required for Health/Medical apps: Organization, including D-U-N-S verification.
- Perform VoiceOver and TalkBack real-device checks.
- Revisit Android optimization/R8 before the February 2027 threshold.

## Closed testing note

The 12-testers-for-14-days requirement applies to qualifying new Personal Play accounts. AdheRa's Health/Medical production path requires an Organization account, so resolve the account type before treating the personal-account testing rule as a release requirement.
