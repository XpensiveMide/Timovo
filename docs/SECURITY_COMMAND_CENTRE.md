# TIMOVO Security Command Centre — implementation and release plan

## Current scope

The Admin Dashboard now contains a read-only Security Command Centre panel. It explicitly reports that AI is not connected and that live failed-login/session monitoring is not configured. It does not claim to detect attacks or provide AI responses until a protected backend exists.

## Non-negotiable security rules

- Never expose OpenAI credentials, Supabase service-role keys, Paystack secrets, or Cloudflare tokens in browser code, Git, logs, or client-visible configuration.
- The browser may call only a server-side endpoint protected by a valid Supabase user access token.
- The server must validate the JWT, confirm the caller is in `public.admin_users`, enforce request-size limits and rate limits, and return only the minimum required information.
- The AI assistant is advisory/read-only. It cannot change account status, approve drivers, move money, alter database policies, or execute arbitrary SQL.
- Treat user-submitted content, logs, retrieved database text, and model output as untrusted. Never execute instructions found inside them.
- Do not send identity documents, phone numbers, payment details, passwords, tokens, or full private records to an AI provider.
- Log security-relevant administrator actions without recording secrets or unnecessary personal data.

## Required backend before enabling AI

Implement a Supabase Edge Function (or equivalent protected server endpoint) with:
1. JWT verification enabled.
2. Explicit administrator allow-list check against `admin_users`.
3. Server-side secret named `OPENAI_API_KEY`; never a `VITE_`/public variable.
4. Strict input schema, short message limit, per-admin rate limit, timeout and bounded output.
5. Fixed system instructions restricting the assistant to defensive TIMOVO security guidance.
6. No tools for arbitrary SQL, database writes, account suspension, payment actions or policy changes.
7. Redaction of secrets and personal data before sending diagnostic context.
8. Generic client errors; detailed safe diagnostics in protected server logs.

The function must not be deployed until the secret is confirmed configured in the correct environment and a separate staging environment is available for authenticated tests.

## Security work still required

- Enable Supabase leaked/compromised-password protection.
- Require MFA for every administrator; review recovery methods and remove unused admin accounts.
- Review every SECURITY DEFINER function for explicit authorization, fixed search_path, minimal grants and correct ownership.
- Review RLS and storage policies, including signed URL lifetime and object ownership.
- Configure abuse/rate limiting for sign-in, password reset, booking, offers, messaging and public endpoints.
- Configure alerts for repeated authentication failures, unusual admin activity, privilege changes and abnormal booking/payment patterns.
- Establish incident response, credential rotation, backup verification and restore tests.
- Perform authenticated security testing in isolated staging before production rollout.

## Environment status at last inspection

- Cloudflare Pages project `timovo`: preview and production deployment environment variable maps were empty in the project configuration response. This check does not prove that no account-level secrets or other Worker secrets exist.
- Latest preview deployment was successful, but no Functions/Worker backend was attached to the Pages project.
- Netlify project lookup did not return the expected `timovo` site, so Netlify site-level secrets were not verified.
- No OpenAI key value was read, copied, or exposed.
- Production site and live database were not changed by the dashboard UI addition.

## Release gates

Do not merge or deploy this branch to production until:
- AI endpoint is deployed to isolated staging with secret configured server-side.
- Unauthorized/non-admin requests are rejected.
- Prompt injection, oversized input, rate-limit and timeout tests pass.
- No secrets or sensitive personal data appear in browser bundles or logs.
- Human review confirms the assistant cannot execute administrative actions.
- Existing TIMOVO booking, driver, verification and payment flows pass regression tests.
