# Design QA — Teal home and Solar Outline
Date: 2026-09-12
Build: 2.3.0+12

## Reference and evidence
Reference: C:/Users/Admin/AppData/Local/Temp/codex-clipboard-8bf3c792-194d-4b03-98f5-6c5907414728.png
Comparison: tmp/teal-refresh/reference-comparison.jpg
Native Flutter captures: tmp/ui-repair/home-384.png and home-narrow-dark.png
Cross-screen review: tmp/teal-refresh/screens-review.jpg
Wallet captures: tmp/ui-repair/wallet-light.png and wallet-dark.png

The source app screen was cropped from the phone illustration and normalized
to 384 logical pixels wide, excluding most device chrome. The rendered home is
384 x 824 at 2x density, at the same initial scroll position. Secondary wallet
and account captures use local fixture data and are component checks.

## Findings and fixes
- Header, centered balance, four glass actions, rounded hero bottom, compact
  summary and recent activity now follow the chosen source hierarchy.
- RTL, Arabic font, IQD and existing app actions are intentional adaptations.
  Fund, wallet and expenses replace the reference exchange-rate card.
- #219EBC with light/dark shades replaces the old purple identity throughout
  home, navigation, accounts, wallet, reports, profile, splash and shared cards.
  Green/red remain income/expense semantics.
- App-owned UI icons use Solar Outline at 24 px, with original outline geometry.
  The Google sign-in brand glyph remains separate.
- Solar's plus/minus constants map to a calculator glyph. Addition now uses the
  real addCircle glyph. Bold overlays and nav duotone SVG usage were removed.
- Large-text QA exposed fixed-height insight-card overflow. Cards now size
  naturally to their content; the 320 px / 1.6x text test passes.
- Primary-fill labels use a deep teal foreground. Only the selected navigation
  tab shows its label; addition stays on the physical left.

## Verification
- Source and rendered images inspected side by side.
- Light/dark home, wallet and account captures reviewed.
- Nav tested at 320, 360, 384, 412 and 600: five destinations, labels, 24 px
  icons, left addition, semantics and rapid changes.
- Home shortcuts, long amounts, large Arabic text and scrolling checked.
- Wallet PDF/planning/commitment callbacks verified in both themes.
- Account/segmented goldens updated after visual review.
- 56 tests passed; flutter analyze reports no issues.
- Release APK built successfully: build/app/outputs/flutter-apk/app-release.apk
  Version 2.3.0+12, approximately 67.4 MB.
- Existing Gradle/AGP/Kotlin future-support warnings do not prevent this build.

## Limits
The phone reconnected after the build. Installed with adb install -r on
SM-S918B (R5CW82V6FHL); adb confirmed versionCode 12 / versionName 2.3.0.
The app opened successfully and a resumed account-details screen showed the new
palette and retained list data. Home/wallet comparison evidence above is from
Flutter test renders. The phone was then in active use in another application,
so further native navigation checks were deferred. Backend/authentication/
storage configuration is unchanged; no application data was cleared.

No open P0/P1/P2 visual findings in the reviewed scope.
final result: passed
