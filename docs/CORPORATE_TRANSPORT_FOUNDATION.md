# TIMOVO corporate transport foundation

This feature branch adds a company-account and travel-approval data foundation, plus a mobile-friendly corporate workspace at `corporate.html`, stacked on the courier delivery branch.

## Included
- Company workspaces with pending-review, active, suspended and closed states.
- Company membership roles: owner, admin, travel manager, employee and finance.
- Owner/admin-controlled membership assignment for existing TIMOVO accounts.
- Cost centres with optional monthly budgets.
- Company travel policies for allowed services, maximum fare, approval threshold, mandatory approval, minimum booking notice and intercity eligibility.
- Corporate travel requests with requester, route labels, requested time, proposed fare, business purpose and cost centre.
- Manager approval/rejection with reviewer identity, decision time and note.
- Secure RLS helper `corporate_is_member` to avoid recursive membership-table policies.
- Client tables are read-only; all writes go through authenticated RPCs.
- `corporate.html` provides company creation, workspace switching, team-role assignment, cost-centre management, travel-policy configuration and request/approval views. The page is linked from the TIMOVO homepage.

## Important limits
- A new company starts in `pending_review`; a company cannot create corporate travel requests until its account is activated by a future verified operations workflow.
- Adding a member currently requires the person's existing TIMOVO user UUID. Email invitations and account provisioning are not implemented.
- Corporate requests do not yet create or dispatch a ride/courier booking. They are approval records only.
- No invoice generation, Paystack billing, employee reimbursements, or actual company charges are implemented.
- No production database, live website, secrets, payment settings or deploy configuration changed.

## Next steps
1. Add company onboarding, member management, cost-centre and policy screens.
2. Build the verified company review and activation workflow.
3. Connect approved corporate requests to the existing ride/courier booking creation paths, retaining the approval record.
4. Add monthly statements and invoice export only after payment/refund reconciliation is complete.
5. Test owner/admin/manager/employee/finance isolation with multiple real test accounts before launch.

This foundation is feature-branch only and is not ready for production use.