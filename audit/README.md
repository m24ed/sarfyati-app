# Release acceptance probes

These probes are intentionally separate from the historical `test/` suite.
Failing expectations represent unresolved release blockers; do not invert them
to make the audit green. No production project is used by the emulator probe.

Run the actual Dart repository acceptance tests:

```text
flutter test --no-pub audit/release_safety_test.dart
```

Run the independent Firestore clients against local rules:

```text
node tmp/receipt-rule-tools/node_modules/firebase-tools/lib/bin/firebase.js emulators:exec --only firestore --config firebase.emulators.json --project demo-release-audit "node audit/firestore_release_probe.cjs"
```

The Node probe writes explicit `passed` values to
`tmp/release-firestore-probe-results.json`; a successful script exit only means
the diagnostic ran to completion, not that its acceptance conditions passed.
See `docs/RELEASE_ACCEPTANCE_AUDIT_2026_10_01_AR.md` for evidence and limits.

## Correction pass (2026-10-01)

See `docs/RELEASE_REMEDIATION_2026_10_01_AR.md` for the current status.
The unchanged old fake-store concurrency test cannot validate transaction retry:
fake_cloud_firestore 3.1.0 invokes its transaction callback directly without
isolation. Real contention and offline rejection now run in
`test/firebase/financial_safety.test.cjs`, included in the rules release suite.
The account-deletion acceptance failure remains unresolved and must not be
reported as passed. The audit probe now tolerates rejected concurrent writes
so it can report remaining findings instead of aborting after the new guard.
