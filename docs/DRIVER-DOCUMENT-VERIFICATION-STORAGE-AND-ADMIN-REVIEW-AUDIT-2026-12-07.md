# TIMOVO — driver document verification, storage and admin review audit

**Date:** 7 December 2026  
**Scope:** Read-only inspection of live Supabase document schema, constraints, RLS, grants, storage bucket configuration, trigger/RPC definitions and current branch frontend.  
**Status:** Audit and remediation plan only. No documents, user records, storage objects, database settings, policies, deployments or production code were changed.

## Executive decision

**NO-GO for public driver onboarding until document controls are tightened and vehicle evidence is tied to a specific vehicle.**

The system has useful foundations: a private driver-document bucket, owner-folder upload/read rules, admin-only document reads, pending-only driver submissions, reviewer metadata, and a notification trigger. But frontend-only file checks, unbounded storage configuration, broad authenticated table grants, direct admin table updates, and driver-level rather than vehicle-level evidence leave important gaps.

## Verified live controls and gaps

### 1. Document categories and metadata

The live `driver_verification_documents` table contains:
- document ID;
- driver ID;
- document type;
- private storage object path;
- review status (pending/approved/rejected);
- review note;
- submission timestamp;
- review timestamp;
- reviewer ID.

The allowed categories are identity, driver's licence, vehicle registration and insurance. The object path is constrained to start with the driver's UUID. There is no vehicle ID, vehicle version, issuing jurisdiction, document number fingerprint, issue date, expiry date, superseded/revoked state or document-specific verification result in the inspected schema.

**Consequence:** vehicle registration and insurance are associated with the driver and category, not provably with a particular vehicle. The current system cannot reliably tell whether a reviewed document belongs to vehicle A or vehicle B, or whether it is still current.

### 2. Private storage is correctly non-public, but has no bucket-side limits

The live `driver-documents` bucket is private. Its `file_size_limit` and `allowed_mime_types` are both NULL (no configured bucket-level restrictions).

Storage policies allow:
- authenticated driver upload into a first-level folder matching their own user UUID;
- driver read of their own folder;
- administrator read of driver documents.

No general public SELECT policy was found for this bucket.

The browser form accepts PDF/JPEG/PNG and checks a 10 MB maximum before upload. This is a client-side check and can be bypassed by a direct Storage API request. The live bucket does not independently enforce those limits. Declared MIME type and filename extension also do not prove the bytes are a safe PDF or image.

**Required:** enforce size and allowed MIME types at bucket level, validate file signatures/content, reject malformed or active content, generate random object names, and keep all document access private and short-lived.

### 3. Driver submission protections

The document INSERT policy requires:
- `driver_id = auth.uid()`;
- `review_status = 'pending'`;
- no reviewer or review timestamp;
- no review note.

Drivers have SELECT access to their own document records. No driver UPDATE policy was found, so ordinary driver updates are blocked by RLS even though table-level grants exist.

The frontend uploads a file first, inserts a metadata row second, and attempts to delete the uploaded object if metadata insertion fails. This is a useful cleanup attempt, but cleanup failure is not independently reconciled and can leave an orphaned private file.

### 4. Administrator review is implemented as direct table UPDATE

The admin page:
- lists recent document rows;
- creates a five-minute signed URL to view the private file;
- allows approve/reject for pending rows;
- prompts for a rejection note;
- directly updates `review_status`, `review_note`, `reviewed_at` and `reviewed_by` from the browser.

The RLS UPDATE policy checks that the caller is an admin and that the resulting row has their reviewer ID, a review timestamp, and approved/rejected status. This is a meaningful gate, but it is not a narrow review RPC or append-only audit event.

The policy's row check does not visibly restrict the administrator's UPDATE to only review fields. The authenticated role also has broad table grants on this table, including DELETE, UPDATE and TRUNCATE. No DELETE policy was found, so row DELETE is RLS-blocked under the inspected policies; however, **TRUNCATE is not protected by row-level security**. The authenticated TRUNCATE grant is an unnecessary privilege and a serious least-privilege concern. This inspection did not attempt to execute TRUNCATE or test exploitation.

**Required:** revoke unnecessary privileges (especially TRUNCATE and broad UPDATE/DELETE where not needed), move decisions into narrowly scoped admin RPCs, and record append-only review events. Verify effective grants and policies after changes in staging.

### 5. Review notification trigger

An AFTER UPDATE OF `review_status` trigger calls `notify_driver_document_review()`. When status changes, it inserts an in-app notification for the driver, including the document type and rejection note/default correction guidance.

This confirms an in-app notification record is created by the trigger. It does not prove push, SMS, email or human follow-up delivery. UI wording should say “in-app notification created” rather than imply external delivery.

### 6. Driver-level approval is not vehicle approval

The live `admin_set_driver_verification` SECURITY DEFINER function:
- requires a signed-in admin listed in `admin_users`;
- accepts approved or rejected;
- before approval, checks that identity, driver's licence, vehicle registration and insurance each have an approved driver-level document row;
- checks that at least one vehicle row exists;
- sets driver verification status and forces driver offline.

It does not validate that registration/insurance belong to the exact vehicle, that documents are current, that a specific vehicle has been approved, or that the driver has an approved vehicle selected. It does not require an admin decision reason, prevent an administrator from reviewing their own documents, or write a durable append-only driver-approval event in the inspected function.

Driver approval must remain separate from vehicle approval. A driver should only be dispatch-eligible when at least one individually approved, current vehicle is eligible.

### 7. Reviewer separation and auditability

The current admin membership table has owner-only SELECT policies; no self-service admin INSERT/UPDATE/DELETE policies were found in the inspected policy list. The document review path checks admin membership. However:
- no self-review prohibition was found in the reviewed function/policy;
- no reviewer role separation was found (for example, document reviewer vs senior approver);
- no append-only document decision history was identified;
- no mandatory reason for approval was required;
- rejected/replaced evidence history and revocation lifecycle are not represented.

For a small early operation, a two-person approval process may be staged for higher-risk cases, but the system should at minimum prevent a reviewer from approving their own driver account or own vehicle.

## Required remediation design

### A. Secure storage
1. Configure the private bucket with server-enforced maximum size and explicit MIME allowlist.
2. Validate file signatures and parseability; do not trust browser MIME or extension.
3. Use random, immutable object names; never overwrite reviewed evidence.
4. Scan/quarantine suspicious files before reviewer access where feasible.
5. Use short-lived signed URLs; do not put private object paths or signed URLs into public profiles, logs or analytics.
6. Reconcile orphaned uploads and failed metadata writes.
7. Record access and review events without exposing document contents.

### B. Document lifecycle and vehicle binding
1. Add vehicle ID and vehicle version to vehicle registration, insurance, roadworthiness and ownership/lease evidence.
2. Add issue/expiry dates and issuer/jurisdiction metadata where applicable.
3. Support pending, approved, rejected, expired, superseded and revoked states.
4. Material vehicle edits invalidate associated approval until new evidence is reviewed.
5. Revalidate expiry before driver availability, offer creation and passenger acceptance.
6. Preserve historical document metadata and accepted booking snapshots without retaining unnecessary sensitive file content indefinitely.

### C. Narrow review workflow
1. Replace browser direct UPDATE with SECURITY DEFINER review RPCs with empty search_path and schema-qualified references.
2. RPC validates admin membership, pending state, allowed transition, reviewer separation, reason length and document/vehicle ownership.
3. Only review columns can change; submitted evidence metadata/object path remain immutable.
4. Append-only audit event records reviewer, action, old/new status, reason, timestamp and document/vehicle version.
5. Notify driver in-app and show precise status; do not imply SMS/email/push or human action unless confirmed.
6. Provide driver correction and appeal workflow with preserved prior decisions.

### D. Least privilege
1. Remove authenticated TRUNCATE from document table and review grants; review all inherited/default grants too.
2. Remove direct UPDATE/DELETE privileges if the application can use narrow RPCs.
3. Keep RLS as defense in depth; RPC authorization must still check admin membership and reviewer rules.
4. Test anon, unrelated driver, document owner, ordinary admin and privileged reviewer separately.
5. Confirm no public Storage read access and that signed URLs expire as expected.

## Required test matrix

- Direct upload of oversized file is rejected by Storage, not merely the browser.
- Disallowed MIME, mismatched extension, malformed PDF/image and active content are rejected/quarantined.
- Driver A cannot upload into or read Driver B's folder.
- Ordinary driver cannot update review status, reviewer metadata, object path or delete evidence.
- Non-admin cannot create signed URLs for another driver's document.
- Admin can review only eligible pending evidence and cannot review own account/vehicle.
- Reviewer cannot alter submitted file path, driver ID, document type or vehicle binding during review.
- Expired/revoked registration or insurance blocks vehicle eligibility.
- A registration document for Vehicle A cannot satisfy Vehicle B's evidence requirement.
- Duplicate/parallel review requests cannot create conflicting decisions.
- Every decision produces an immutable audit event and correct in-app notification.
- Failed metadata insert and failed object cleanup are detected and reconciled.
- Effective grants, including TRUNCATE and inherited/default ACLs, are verified after remediation.

## Safe rollout order

1. Recover authoritative migration history and verify database plus Storage backup/restore before schema or permission changes.
2. Build new metadata, audit events, RLS and review RPCs in isolated staging.
3. Configure bucket-side limits and content validation in staging.
4. Migrate existing driver-level documents carefully; do not automatically assume they belong to a particular vehicle.
5. Add vehicle-specific review and expiry checks to availability, offers and acceptance.
6. Test all permission and upload cases with separate test accounts.
7. Only then consider a staged pilot after the other payment, emergency-response, backup and real-device release gates pass.

## Release decision

**NO-GO.** Private storage and basic reviewer checks exist, but server-side upload limits, vehicle-specific evidence binding, narrow immutable review workflow and least-privilege grants are not yet sufficient for safe public driver onboarding.

No production migration, SQL write, permission change, document access, upload, deployment or live account change was performed.
