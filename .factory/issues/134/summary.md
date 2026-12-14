# Issue #134 summary — Feed panel follows controls auto-hide

## What shipped
Feed panel (open form and shut toggle bar) now hides exactly when controls auto-hide (`ControlsState.visible == false`, playing + inactive) and reappears on the same triggers (mouse move, any key, pause pins visible). Single source of truth — no second timer/state. Hosting restructured to constant `Visibility(maintainState: true) > SizedBox(panelOpen ? panelWidth : null) > FeedPanel`, replacing an open/shut ternary that unmounted the panel on toggle; draft text, scroll position, and entries all survive hide/show and shut/open cycles. Insets (besidePanel/titleRight) derive from feedShown, so the video reclaims the freed width while hidden and restores exact prior insets on show.

## Commits
- `2e6a9c3` hide feed with controls · `e8afa25` tests (9 new) — stacked on #130 (`09958f4`), plan `6e0ce73`

## Verification
Read-only verify PASS: analyze clean, full suite 714 (705 base + 9 new), 800×600 no-overflow shown+hidden. Red-on-base discriminates (+3/−6 by construction, builder-observed). Hidden subtree is semantics-excluded and hit-test-disabled (Visibility defaults).

## Residuals
- Ask-box focus (not draft) is dropped by ExcludeFocus while hidden; first resumed keystroke wakes panel without typing; re-click or `A` refocuses. Follow-up candidate alongside #135.
- Pre-existing 640×480 control-bar Row overflow verified base-identical; owned by #135 (responsive hunt).
- Feed toggles instantly while control bar fades (existing instant panel toggle; no panel-motion token).
