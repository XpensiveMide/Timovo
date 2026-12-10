# TIMOVO Preview Review Checklist

Use this checklist on the feature-branch preview only. Do not merge or promote to production based solely on a visual review.

- [ ] Homepage loads on mobile Safari.
- [ ] Sign-up and sign-in screens render without layout overflow.
- [ ] Passenger and driver dashboards are reachable after authentication.
- [ ] Booking, offer, acceptance, cancellation and trip-status paths are tested with isolated test accounts only.
- [ ] Driver fare proposal remains driver-set; passenger bidding is not introduced.
- [ ] Payment is tested only in provider test mode and never with a real charge.
- [ ] Private verification documents and other users' records are not exposed.
- [ ] Network loss, reconnect and offline shell behaviour are checked.
- [ ] No production database records are used as test fixtures.
- [ ] Production branch and production deployment remain unchanged until explicit release approval.
