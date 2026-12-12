# TIMOVO driver guide preview checklist

Scope: static public driver/courier onboarding information page linked from the main recruitment section.

## Phone review
- Open `/driver-guide.html` from the Pages preview on an iPhone.
- Check layout at narrow phone width; no horizontal scrolling or clipped text.
- Check the application buttons open the existing TIMOVO recruitment section.
- Check the share button opens the native share sheet or gives a usable copy/manual-share fallback.
- Check the page clearly distinguishes recruitment towns from active trip areas.
- Check it does not promise approval, guaranteed trips, income, live dispatch, or an automatic driver assignment.
- Check driver-set fare offers are described as offers that passengers may accept or decline.
- Check the document and conduct guidance is readable and does not request users to send identity documents through the guide page.

## Safety boundary
- Static page only: no Supabase writes, account creation, document upload, payment, booking, dispatch, location tracking, or AI call is implemented by this page.
- Keep the pull request in draft until the page and links have been reviewed on a phone.
- Do not merge or deploy to production without an explicit release decision.

## Test limitation
- The Pages preview is for visual review. Do not sign in, submit a booking, upload a document, or make a payment from the preview.
