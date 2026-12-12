# Sarfiyati engineering requirements

Read `docs/CLEAN_CODE_REQUIREMENTS_AR.md` before changing the architecture. It is
the user's standing instruction, not a mandate for a wholesale rewrite.

- Refactor one responsibility at a time. Establish feature tests before editing,
  run them after each extraction, and preserve behavior, data and permissions.
- Keep GetX. Inject dependencies explicitly into business logic; avoid deep
  `Get.find()` calls in domain and application code.
- Separate pages, forms, state, validation and financial operations by purpose.
  Line counts alone are not a reason to split a file. Do not replace a large page
  with an equally large controller or generic widget.
- Widgets display state, gather input and invoke actions. Balance mutations,
  ledger entries, transfers and refunds belong outside widgets.
- Add no new domains to AppRepository. Extract focused repositories gradually;
  retain compatibility facades where necessary to avoid breaking callers.
- Use typed boundaries for new financial code; serialization maps belong in
  data mappers. Migrate existing boundaries in separately verified steps.
- Keep feature-specific code inside its feature. Core contains truly shared
  responsibilities only. Prefer descriptive file names and clarity over reuse.
- Do not combine a refactor with UI redesign, data migration or business-rule
  changes. Preserve import compatibility when extracting public widgets.
- Completion requires passing relevant tests, clear dependency direction, no
  cycles or duplicate business logic, and an updated handoff with remaining work.
- Do not deploy local Firestore rules wholesale: local and published rules have
  different histories. A refactor does not authorize data or permission changes.

The user has authorized installing completed, tested Android updates on the
connected phone. Preserve app identity/signing and user data; never uninstall to
work around installation failures. If the phone is unavailable, report it.
