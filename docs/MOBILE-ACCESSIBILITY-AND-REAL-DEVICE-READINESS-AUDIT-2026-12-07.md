# TIMOVO — mobile usability, accessibility and real-device readiness audit

**Date:** 7 December 2026  
**Scope:** Read-only source inspection of the feature branch; no device farm or physical-device session was available  
**Status:** Findings and remediation plan only

## Summary

The current single-page interface has a mobile viewport declaration, responsive two-column form collapse, a two-column service selector on narrow screens, flexible action rows and a centered content width. These are useful foundations.

However, this is not yet a verified mobile-ready or accessible release. The source has incomplete form-label associations, no authored keyboard-focus treatment, very small helper/label text, limited responsive layout rules for dense dashboards, and no verified screen-reader, keyboard, zoom, reduced-motion, or real iOS/Android testing. A responsive CSS rule is not proof of correct behavior on actual devices.

## What the source already does well

- Declares UTF-8 and a device-width viewport.
- Uses border-box sizing and fluid hero typography with `clamp()`.
- Uses a maximum content width and responsive padding.
- Collapses the main form's two-column row to one column at 650px.
- Changes the five-column service grid to two columns on small screens.
- Allows action rows to wrap.
- Uses semantic `header`, `main`, `section`, `form`, `label`, `button`, and heading elements in key areas.
- Uses textContent for many dynamically rendered user-controlled text fields, reducing HTML injection risk.
- Provides descriptive alt text for the profile photo preview.
- Uses explicit status text in many account and booking flows.

## Accessibility gaps identified in source

### 1. Labels are not consistently associated with controls

Several labels appear immediately before inputs but do not use `for` or wrap the control. Examples include email, password, full name, phone number, pickup, destination, state, city, vehicle and new password. Visual proximity is not a reliable programmatic label.

**Fix:** Give every input/select a stable unique id and matching label `for`. Keep helper text connected with `aria-describedby` where useful. Verify every control has an accessible name.

### 2. Keyboard focus is not visibly designed

The inspected stylesheet has no explicit `:focus-visible` treatment. Browser defaults vary, and custom button styles can make keyboard focus hard to notice.

**Fix:** Add a high-contrast visible focus ring for buttons, links, inputs and selects; never remove outlines without a replacement. Test keyboard-only navigation in logical reading order.

### 3. Text and control sizing need review

Many labels are 11px and helper text is 12px. This can be difficult to read on a phone. Some dynamically rendered cards use 11–13px text. Small text should not carry essential safety, fare or status information.

**Fix:** Increase ordinary body/helper text to comfortable mobile sizes; retain compact typography only for nonessential metadata. Ensure touch targets meet a 44×44 CSS-pixel design target where practical, with spacing between adjacent actions.

### 4. Status updates need assistive-technology announcements

Status messages are often written into ordinary `div` or `p` elements. They are not consistently declared as live regions. A screen-reader user may not hear booking, payment, cancellation or connection updates.

**Fix:** Use restrained `role="status"` / `aria-live="polite"` for routine updates and `role="alert"` only for urgent blocking errors. Avoid announcing every realtime refresh or duplicating announcements.

### 5. Service selection needs programmatic selected state

The service buttons use a visual `.active` class. The inspected markup does not expose the selected state through `aria-pressed` or an equivalent control pattern.

**Fix:** Use a button group with `aria-pressed="true/false"`, or a correctly implemented radio group. Keep visual and accessible selected states synchronized.

### 6. Heading and navigation structure

The page uses headings, but a long single-page experience with passenger, driver and admin panels needs a clear skip link, landmark structure, and a predictable heading hierarchy. Admin and driver content should not create confusing reading order for users who cannot see the page layout.

**Fix:** Add a skip-to-main link, meaningful section headings, and role-appropriate navigation. Hide irrelevant role panels from both visual and accessibility trees.

## Mobile layout and usability risks

- The five-service grid becomes two columns at 650px, but there is no separate rule for very narrow widths or large text/zoom.
- The header is a fixed flex row with a long slogan; at narrow widths or enlarged text, it may crowd or wrap awkwardly.
- Several dashboard cards use inline styles and long identifiers/addresses; inspect for horizontal overflow at 320px width and 200% zoom.
- Admin review cards contain multiple actions, long UUIDs and document links; they need responsive wrapping and clear action grouping.
- Driver vehicle and trip information must remain readable without horizontal scrolling.
- Forms should preserve entered values after recoverable network errors and prevent accidental duplicate submissions.
- Connection loss and stale live data need visible, understandable indicators; users must be able to refresh canonical state.
- The current page should not imply background location sharing or guaranteed live tracking when the browser is suspended.

## Security and privacy considerations that affect UX

- Never expose full driver document URLs beyond short-lived signed links; make link expiry and privacy clear.
- Ensure passenger-facing vehicle identity is the immutable vehicle assigned to that booking, not the driver's most recently added vehicle.
- Explain location permission purpose before requesting it; provide a clear stop-sharing control and visible sharing state.
- Do not describe emergency reports as actively monitored or staff-notified unless a real staffed alerting path confirms receipt.
- Avoid placing sensitive personal details in notifications visible on lock screens.
- Keep call, voice-note and video-call controls hidden until the protected server signalling, storage, permissions and abuse controls are implemented.

## Real-device test matrix — not yet performed

| Platform | Required test |
|---|---|
| iPhone Safari | Sign-up, login, password reset, profile, booking, fare offer, acceptance, cancellation, chat, location permission, screen lock and app switching |
| Android Chrome | Same functional journey, keyboard behavior, permissions, notification behavior and network switching |
| Small viewport | 320px, 360px and 390px widths; no horizontal page overflow |
| Zoom/text | 200% browser zoom and enlarged system text; content/actions remain usable |
| Keyboard | Tab order, visible focus, Enter/Space activation, Escape for dialogs, no keyboard traps |
| Screen reader | VoiceOver and TalkBack labels, headings, live updates, errors and dialogs |
| Connectivity | Offline, slow network, reconnect, stale Realtime channel, duplicate taps and refresh reconciliation |
| Location | Denied permission, approximate permission, GPS unavailable, stale coordinates, app background and foreground |
| Media | Camera/microphone permission denied, interrupted call, incoming-call privacy and cleanup — only after media features exist |

## Release-blocking acceptance criteria

1. Every form control has a programmatic accessible name and relevant description.
2. Keyboard focus is visible and all key journeys work without touch.
3. Status and error updates are announced without excessive repetition.
4. Service selection exposes selected state to assistive technology.
5. 320px layout and 200% zoom have no clipped controls or page-level horizontal scrolling.
6. Passenger and driver critical actions have appropriately sized touch targets and confirmation for destructive actions.
7. VoiceOver and TalkBack tests pass for booking, offer acceptance, cancellation and safety reporting.
8. iOS Safari and Android Chrome complete full test journeys without duplicate booking/offer actions or stale status.
9. App background/resume and network reconnection restore canonical server state.
10. Location sharing is transparent and can be stopped; no unsupported background-tracking promise is made.
11. Any safety or support message accurately reflects whether a human operator actually received the report.

## Recommended free-first remediation order

1. Add explicit label associations and accessible descriptions.
2. Add keyboard focus styling, skip link, and accessible selected states.
3. Improve mobile text sizing, touch targets and narrow-screen wrapping.
4. Add accessible status announcements and accessible dialog behavior.
5. Test at 320px/360px/390px and 200% zoom using browser developer tools.
6. Run iPhone Safari with VoiceOver and Android Chrome with TalkBack.
7. Test slow/offline/reconnect scenarios and location permission states.
8. Only then consider a controlled pilot after the separate dispatch, payment, safety and backup release gates are satisfied.

## Release decision

**NO-GO for declaring mobile/accessibility readiness.** The responsive foundations are present, but source inspection found concrete accessibility gaps and no evidence of completed real-device testing. This audit does not certify WCAG conformance.

No production files, user records, database settings, live accounts or deployments were changed.
