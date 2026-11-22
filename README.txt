TIMOVO — FIRST FRONT-END PROTOTYPE

Files:
- index.html: responsive customer-facing prototype
- manifest.webmanifest: installable PWA metadata
- sw.js: basic offline cache
- timovo-brand-board.png: visual identity presentation

IMPORTANT
This is a visual/front-end prototype only. It does not create real bookings, dispatch drivers, store customer details, provide live GPS, process payments, or verify drivers. Do not collect real customer information with this prototype.

NEXT BUILD STEPS
1. Create a new GitHub repository named timovo (keep it separate from EquipMarket).
2. Upload the contents of this folder to the repository root.
3. Import that repository into a new Netlify site, with no build command and publish directory set to ".".
4. Connect a brand-new Supabase project for authentication, database and real-time trip updates.
5. Implement role-based access, booking state transitions, driver approval, safety workflows, mapping, notifications and payments before public operations.

A custom domain, app-store publication, some maps/geocoding, SMS/OTP, payment processing, insurance, regulatory approvals and production-scale hosting may incur costs. Free tiers are suitable for prototyping, not a promise of zero lifetime operating costs.
