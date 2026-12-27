# TIMOVO full release integration

Target: one complete TIMOVO website, Android app and iOS app, using the existing Cloudflare Pages and Supabase production system. This branch is integration only; do not deploy it or apply database migrations without explicit production approval.

## Verified baseline
Production main includes the public driver registration wording update (32e09f9d5b24515cf0c1989d4352cafa2e555042). All seven readiness PRs were individually mergeable when inspected, contrary to the earlier report. They share an older base; integrating them sequentially may create overlapping changes. Never overwrite newer main with stale branch content.

## Integration order
1. Preserve current production homepage and Cloudflare URL. Remove stale Netlify references when integrating native changes.
2. Integrate account/profile and native mobile work, then payments, booking, parcel, recovery and privacy work; resolve shared files against the latest integration branch.
3. Run all regression workflows and inspect failures; do not assume branch CI applies to combined code.
4. Verify isolated acceptance data and real-device account/booking flows. Never use production customer data for testing.
5. Confirm Supabase auth callback allowlist and canonical URL before native authentication release.
6. Verify release signing, store listing, privacy disclosures, support contact, account deletion, and store testing/review requirements.
7. Keep unapproved transport operations and live payments disabled; public account registration and driver applications are separate from ride activation.

## Store blockers
Android requires secure release signing and Google Play testing/review. iOS requires Apple Developer membership, signing and App Store review. No credentials belong in source or chat. Unsigned CI builds are not store submissions.

## Release evidence
Record exact integration commit, workflow URLs, device results, migration review, and store status before promotion. No public launch claim without verified deployment and store evidence.
