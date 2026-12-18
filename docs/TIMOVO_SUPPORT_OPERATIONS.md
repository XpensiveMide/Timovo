# TIMOVO Support Operations

## Official public contact

- Support email: timovo.official@gmail.com
- Public contact links are provided in the website footer, Safety & Support panel, signed-in Support Centre, and driver recruitment information.
- These links open the visitor's own email application with a TIMOVO support subject. They do not send mail automatically.

## In-app support workflow

The signed-in Support Centre remains the primary case-management channel.

- Customers and drivers open cases through `customer_open_support_case`.
- Customers can view their own cases through `customer_list_support_cases` and reply through `customer_send_support_message`.
- Administrators access the queue through `admin_list_support_cases` and reply/update status through `admin_reply_support_case`.
- The administrator list and reply functions call the administrator MFA assertion and independently check the administrator allow-list.
- Case ownership is enforced server-side. Customer booking references must belong to the submitting account.
- Safety cases are assigned urgent priority.
- New cases and replies create in-app notifications for the relevant administrator/customer accounts.

## Email delivery status

No transactional email sender is connected by this support workflow. In-app notifications are not email notifications. A support case or reply does not currently guarantee an email to timovo.official@gmail.com or to the customer.

Before enabling automated email:
1. Select and approve a transactional email provider.
2. Verify a TIMOVO-controlled sending domain and configure SPF, DKIM and DMARC.
3. Store provider credentials only as server-side secrets.
4. Send notifications from a server-side function after successful case/message commits; never expose provider keys in browser code.
5. Use an outbox/retry design with idempotency so provider timeouts do not create duplicate messages.
6. Keep message bodies and personal/booking data out of subject lines and logs; send only a minimal notification and direct the recipient to the authenticated Support Centre.
7. Add delivery-status monitoring, bounce handling, rate limits and an unsubscribe/notification-preference policy where applicable.
8. Test with non-production accounts and a verified test recipient before any production enablement.

## Release boundary

This document records the current feature-branch behavior. It does not connect Gmail, configure SMTP, send email, apply database migrations or deploy the website. Existing support cases and in-app notifications must remain intact during any later email integration.
