# TIMOVO iPhone acceptance — pilot gate

Status: NOT RUN. Static CI is not device acceptance. Use an isolated preview backed only by disposable test accounts/data. Never submit real personal documents, payment details or production bookings. If preview isolation cannot be verified, stop.

## Device and evidence
Record date, device model, iOS version, Safari version (iOS version), preview commit, viewport orientation, tester initials. Record PASS/FAIL/BLOCKED for each check; attach redacted screenshots and console errors where available. Do not include tokens, passwords, personal documents or payment details.

## Accounts
- [ ] Register test passenger; verify email and sign in.
- [ ] Reload and reopen Safari; confirm correct account/session.
- [ ] Sign out; confirm private screens unavailable.
- [ ] Request password recovery; complete test recovery; confirm old password rejected and new password works.
- [ ] Save display name and test avatar; reload, close/reopen Safari, confirm persistence.
- [ ] Sign in as second disposable account; confirm no cross-account profile or booking data.

## Mobile and booking
- [ ] Portrait and landscape; 320px narrow viewport if available; no horizontal page overflow, clipped buttons or inaccessible dialogs.
- [ ] Zoom to 200%; controls and text remain usable.
- [ ] Open keyboard on forms; focused field and submit button remain reachable; safe-area insets respected.
- [ ] Back navigation, reload and interrupted network do not duplicate booking.
- [ ] Create only a disposable Ado-Ekiti car test booking if isolated test backend is confirmed; verify pending/unassigned state and no live dispatch.
- [ ] Verify parcel booking is unavailable.
- [ ] Screen reader labels, keyboard focus, reduced motion and visible error messages checked.
- [ ] Background and foreground app, lock/unlock and weak network retry tested.

## Decision
All critical checks must pass on physical iPhone before pilot sign-off. Any failed account isolation, duplicate booking, profile loss, or recovery failure is NO-GO. Record issue, reproduction, expected vs actual, and retest commit. Automated checks do not waive this gate.
