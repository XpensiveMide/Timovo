# TIMOVO Focused RLS Policy Semantics Review — 2026-12-09

## Scope
Read-only inspection of the current PostgreSQL row-level security policy definitions for four tables previously flagged by the Supabase performance advisor. No rows from these tables were read; only policy metadata and expressions were inspected.

## Findings

### 1. `public.admin_users`
Two authenticated SELECT policies exist:
- `Admins can view their own admin record`
- `Users can verify their own admin membership`

Both have the identical USING expression: `user_id = auth.uid()`.

**Assessment:** These are semantically duplicate self-row policies. The duplicate is a candidate for later consolidation, but it is not evidence of an access-control bypass. Preserve self-membership lookup behavior and test admin authorization helpers before consolidating.

### 2. `public.driver_verification_documents`
- INSERT: driver can submit only their own document, initially pending, with review metadata unset.
- SELECT: one policy allows admin users to view all documents; another allows a driver to view their own.
- UPDATE: admin membership required; resulting row must record the current user as reviewer, a non-null review timestamp, and status approved or rejected.

**Assessment:** The two SELECT policies represent intentionally distinct audiences and should not be merged merely to silence a performance warning. Review whether admin membership checks should also require an active/admin status flag, based on the actual `admin_users` schema and established admin model. Test owner and non-admin isolation.

### 3. `public.trip_reviews`
Three authenticated SELECT policies:
- admins can view reviews;
- reviewees can view reviews received;
- reviewers can view reviews they authored.

**Assessment:** These are distinct product access paths, not obvious duplicates. Their permissive OR behavior means a user sees a row if any one condition matches. Verify that review visibility is intended for both parties and that no private moderation fields should be separated from participant-visible review data.

### 4. `public.trip_safety_reports`
Two authenticated SELECT policies:
- admins can view reports;
- reporters can view reports they submitted.

**Assessment:** These are distinct operational and reporter-access paths. Confirm that reported users do not gain access through another policy or RPC, and that admin review fields are not unintentionally exposed to reporters.

## Consolidated findings
- `admin_users`: two identical self-row SELECT policies; duplicate consolidation candidate.
- `driver_verification_documents`: two different SELECT audiences; preserve and test.
- `trip_reviews`: three different SELECT audiences; preserve and test.
- `trip_safety_reports`: two different SELECT audiences; preserve and test.

The performance advisor's multiple-permissive-policy warnings are not, by themselves, proof of a security vulnerability. PostgreSQL permissive policies combine using OR semantics. A safe review must consider all policies, grants, views, RPC functions, and Storage access together.

## Required isolated tests before any change
1. Admin user can read their own admin membership row; unrelated user cannot.
2. Driver A can insert and read only their own pending verification documents.
3. Driver A cannot set reviewer, review timestamp, approved/rejected status, or review note during initial submission.
4. Non-admin cannot read or update another driver's verification document.
5. Admin can review a document and cannot impersonate another reviewer.
6. Reviewer and reviewee can see only the review rows intended by product policy.
7. Unrelated passenger cannot read either party's review.
8. Reporter can read own safety report; unrelated user and reported party cannot read it unless explicitly authorized by a separate approved workflow.
9. Admin can read and review safety reports according to role permissions.
10. Repeat checks through table access, exposed views, RPC functions and Storage endpoints where applicable.

## Recommendation
Do not change production policies now. First complete database/Auth/Storage backup and isolated restore. Then run the above synthetic identity tests. If the duplicate `admin_users` SELECT policy is still present in the restored test environment, consolidate only after proving no dependent behavior changes. Leave the other distinct audience policies intact unless tests reveal a concrete issue.

## Safety boundary
Read-only policy catalog inspection only. No policy, grant, function, data, account, Storage object, secret, deployment or infrastructure was changed. No behavioral test, backup or restore was executed.
