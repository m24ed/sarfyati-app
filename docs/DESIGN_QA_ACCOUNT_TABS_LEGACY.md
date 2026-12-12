# Design QA — Account segmented navigation

- Source visual truth: `C:\Users\mohamed\Pictures\Screenshots\Screenshot 2026-07-13 145817.png`
- Implementation screenshot: `C:\flutter project\sarfiyat_app_0.5\test\goldens\account_segmented_tab_bar.png`
- Combined comparison: `C:\flutter project\sarfiyat_app_0.5\tmp\design-qa\account-tabs-comparison.png`
- Viewport: 360 logical pixels wide for the implemented component, RTL, light theme.
- State: first account tab selected; all four current account destinations visible.

## Full-view comparison evidence

The full component comparison shows the same visual structure as the source: a white rounded outer rail, one high-contrast rounded selected segment, compact text labels, and a subtle shadow separating the control from the page background. Purple replaces the source's black selected state intentionally to follow the application's primary color requested by the user.

## Focused region comparison evidence

No additional crop was needed because the implementation evidence is already a focused component capture and every label, radius, border, shadow, and selected state is readable in the combined comparison.

## Required fidelity surfaces

- Fonts and typography: IBM Plex Sans Arabic is loaded in the capture; weights and single-line labels are clear. The long labels scale down instead of clipping.
- Spacing and layout rhythm: 54px rail, 5px inset, 44px tabs, circular 22–28px radii, and equal-width destinations preserve the source's compact pill rhythm.
- Colors and visual tokens: surface, outline, shadow, and `AppColors.primary` are used from the existing design system. Contrast is sufficient in selected and unselected states.
- Image quality and asset fidelity: no raster assets or custom icons are required for this text-only control; the reference's core treatment is reproduced with native Flutter surfaces.
- Copy and content: the account's existing Arabic destinations are preserved: القوائم، المصروف الخاص، العملاء، السلف الموزعة.

## Findings

- No actionable P0/P1/P2 differences remain.
- P3: the source contains two English destinations while the implementation contains four Arabic destinations. This is an intentional product constraint that preserves current account functionality.

## Interaction verification

- Selecting «العملاء» changes the active tab to index 2.
- The unified bottom action renders at 54px height and triggers its callback.
- Flutter analysis reports no issues.

## Comparison history

1. Initial capture revealed missing Arabic glyphs in the test environment.
2. The application font files were loaded in the visual test and the capture was regenerated.
3. The capture was switched to RTL to match the production application's Arabic directionality.
4. Post-fix evidence is the combined comparison listed above; no P0/P1/P2 findings remain.

## Implementation checklist

- [x] Place the segmented rail below the account summary card.
- [x] Use the application's purple selected state.
- [x] Preserve all existing account destinations.
- [x] Unify list, private expense, advance, and client actions as full-width bottom buttons.
- [x] Verify RTL labels, interaction, and responsive fit.

final result: passed
