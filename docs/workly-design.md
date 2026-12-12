# Workly visual adaptation

Reference: https://www.behance.net/gallery/248706957/Workly-Employee-Management-System

The reference is a case study with rendered mobile screens, not an exported component specification. Colors and geometry are visually derived, not claimed as exact source tokens.

## Applied
- Blue primary actions (#4967F0, adjusted for white-label contrast); brighter #4D6BFF progress accents.
- Near-black canvas #050609, charcoal cards #1A1B20, blue header glow #192653.
- Dark mode only: system and previously saved light preferences are ignored; the appearance switch and its controller were removed. Android launch backgrounds also use #050609.
- Rounded pill buttons, inputs and segmented filters; 18 px cards; subtle borders and shadows.
- Shared navigation, dialogs, sheets, tables, chips, switches, checkboxes and progress indicators use the central theme.
- Finance cards use a navy/blue gradient and readable Arabic button labels.
- IBM Plex Sans Arabic and Solar outline icons remain the Arabic-compatible typography/icon system.
- Existing financial semantics, routes and calculations are preserved.

## Validation
- Flutter widget tests include contrast, RTL, narrow layouts, large text, navigation, dialogs and financial calculations.
- Actual component renders: test/goldens/workly_dark.png.
- Existing accounts and segmented-control visual baselines updated and inspected.
- Two pre-existing compilation blockers repaired: missing HomeFinanceTool enum and missing closing list bracket in WalletPlanningTab.
- Release APK rebuilt and installed as an in-place update on the connected Android phone.


## Home oval hero
- Convex oval lower edge with layered blue radial glows and circular shortcuts.
- Separate fund and wallet balances with independent hide/show controls; duplicate balances removed from the summary strip.
- Shortcuts open budget, all commitments (advances and debts), reports and client directory.
- 60 tests pass, including independent visibility, shortcut routing and narrow layouts with larger Arabic text.

