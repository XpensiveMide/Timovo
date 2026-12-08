# TIMOVO mobile usability and accessibility audit

**Date:** 8 December 2026  
**Branch:** `feature/timovo-live-trip-map`  
**Inspected file:** `index.html` (feature branch)  
**Scope:** Static source inspection only. No browser/device automation or live-user testing was performed.  
**Production safety:** No code, database, account, booking, payment, Storage or deployment changes were made.

## 1. Positive foundations

- The document declares English, UTF-8 and a responsive viewport.
- The page has a centered maximum-width layout and uses flexible sizing for the hero heading.
- A mobile breakpoint at 650px collapses the two-column form rows and changes the service grid to two columns.
- Inputs and buttons inherit a consistent font; inputs/selects are full-width with 13px padding.
- Main content is grouped into readable panels, and several dynamic status areas use plain text feedback.
- Some file and image inputs have explicit labels and the profile image has alternative text.

## 2. Gaps found in source

### P0/P1 accessibility and mobile interaction

1. **No visible keyboard focus styling found.** The inspected stylesheet has no `:focus` or `:focus-visible` rules. Keyboard users may not be able to see which control is active.
2. **Most labels are not programmatically associated with their inputs.** Of 21 label elements, only the profile-photo label was found with a `for` attribute in the static markup. Labels placed immediately before inputs do not associate automatically unless they wrap the control.
3. **No ARIA attributes were found in the inspected static source.** Dynamic widgets may need accessible names, state announcements and descriptions. This is a source finding, not a complete accessibility conformance test.
4. **No skip link was found.** Keyboard and screen-reader users have no explicit skip-to-main-content shortcut.
5. **Only one simple mobile breakpoint exists.** The breakpoint handles the service grid, form rows and hero padding; there are no explicit rules for very narrow screens, landscape orientation, large text or tablet layouts.
6. **Small text is used in several places.** Labels are 11px, muted copy is 12px, and footer text is 11px. These sizes may be difficult to read on small screens.
7. **Tap-target dimensions are not explicitly guaranteed.** Buttons have 13px vertical padding, while compact pills and some service controls may be smaller. Verify actual rendered hit areas against WCAG 2.2 target-size guidance.
8. **No reduced-motion preference handling was found.** Add `prefers-reduced-motion` handling if transitions/animations are introduced.
9. **No systematic disabled/loading state contract was found.** Some actions disable while requests run, but this should be consistent across booking, fare offers, uploads, cancellation and payment controls.
10. **The static source includes several buttons without explicit `type`.** Outside forms this defaults to submit only when placed in a form; dynamically generated controls should always set `type="button"` unless they intentionally submit.

### P1 resilience and clarity

- No explicit small-screen navigation pattern is visible in the inspected page; the current header is a brand row rather than a navigation menu.
- Error and status messages should use appropriate live-region semantics so screen readers announce asynchronous outcomes.
- Confirm dialogs and prompts are used in trip actions. These can be difficult on mobile and do not provide a consistent accessible in-app experience.
- No skip-link, focus-return or focus-management behaviour was found for dynamically rendered panels.
- Source inspection cannot establish actual iOS Safari/Android Chrome layout, touch behaviour, screen-reader output, keyboard behaviour, or network resilience. Those require real-device or browser automation testing.

## 3. Recommended repair order

1. Add a visible `:focus-visible` outline with adequate contrast for links, buttons, inputs and custom controls.
2. Give every input a stable ID and connect its visible label with `for`; ensure dynamically created controls have accessible names.
3. Add a skip-to-main-content link and semantic navigation landmarks.
4. Add `role="status" aria-live="polite"` to routine status areas and `role="alert"` only for urgent errors; avoid announcing every map refresh.
5. Increase small text to comfortable sizes and verify contrast against the actual theme.
6. Set and test minimum touch target dimensions, spacing and safe-area padding for iPhone devices.
7. Add breakpoints for narrow phones, landscape and tablet; test long city names, long passenger names, large text and browser zoom.
8. Standardise loading/disabled states and prevent double submissions without hiding errors.
9. Replace blocking prompt/confirm flows with accessible in-app dialogs where practical, including focus trapping, Escape handling and focus restoration.
10. Run a device/browser matrix: iPhone Safari with VoiceOver, Android Chrome with TalkBack, keyboard-only desktop, 200% zoom, slow network and offline/reconnect.

## 4. Acceptance checks before pilot

- Every input has an announced label and required/invalid state.
- All functions are reachable and usable by keyboard and screen reader.
- Focus is always visible and moves predictably after dialogs and dynamic updates.
- Text remains readable at 200% zoom without horizontal page scrolling.
- Touch controls are comfortably tappable and do not overlap.
- Booking, offer, cancellation and payment actions show progress, prevent duplicate taps and clearly explain failure/retry.
- Passenger and driver screens remain usable on narrow iPhones and common Android devices.
- No screen implies that a trip, payment or safety report succeeded until the server confirms it.

## 5. Release decision

**NO-GO for public dispatch remains unchanged.** This is a source-level audit, not a completed accessibility certification or device test. The responsive foundation is present, but accessible labeling, focus visibility, touch-target verification and real-device validation are still required.

No production changes were made.
