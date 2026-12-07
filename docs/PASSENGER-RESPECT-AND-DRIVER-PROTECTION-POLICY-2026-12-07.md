# TIMOVO Passenger Respect and Driver Protection Policy — 2026-12-07

**Status: proposed product and operations policy. Documentation only; not deployed or enforced in production.**

## Purpose

TIMOVO is committed to a safe, respectful and professional experience for passengers and drivers. Drivers are people providing a service and must be treated with dignity. Passengers must be able to travel without misconduct by drivers, and drivers must be able to work without abuse, intimidation, threats, harassment or violence from passengers.

This policy applies before pickup, at pickup, during the trip, at drop-off, and in calls, messages, reports and post-trip contact connected to a TIMOVO booking.

## Passenger commitment shown before first booking

> **TIMOVO PASSENGER RESPECT COMMITMENT**
>
> TIMOVO expects every passenger to treat drivers with respect and dignity.
>
> By using TIMOVO, I agree that I will:
>
> - Speak to drivers respectfully and communicate clearly.
> - Never insult, threaten, intimidate, harass, discriminate against, bully, or physically assault a driver.
> - Never use abusive, violent, sexually harassing, or threatening language or behaviour.
> - Follow reasonable safety instructions, including seat-belt and safe pickup/drop-off requirements.
> - Be ready at the agreed pickup point, or communicate delays honestly.
> - Never pressure a driver to speed, break traffic laws, carry unsafe loads, or perform an unsafe or unlawful task.
> - Never damage, tamper with, or interfere with a driver's vehicle, phone, or safety equipment.
> - Pay the agreed fare through the approved process and raise disputes through TIMOVO rather than threatening or abusing the driver.
> - Use the in-app complaint and emergency reporting channels honestly and without retaliation.
> - Respect the driver's privacy and not publish personal information, images, or recordings to threaten, shame, or harass them.
>
> I understand that threats, violence, harassment, property damage, fare fraud, or repeated serious misconduct can lead to booking restrictions, temporary suspension, or removal from TIMOVO, subject to a fair review.
>
> I understand that these rules also protect me: TIMOVO does not tolerate misconduct by drivers against passengers.

## Prohibited passenger conduct

Examples include, but are not limited to:

- Physical assault, attempted assault, fighting, pushing, hitting, spitting, or throwing objects.
- Threatening to hurt a driver, their family, property, or livelihood.
- Blocking a driver from leaving a situation where it is safe and lawful to do so.
- Verbal abuse, repeated insults, intimidation, bullying, or discriminatory slurs.
- Sexual harassment, unwanted touching, coercion, or stalking.
- Deliberately damaging, stealing, or tampering with a vehicle or driver property.
- Demanding unsafe driving, illegal stops, overloading, or unlawful conduct.
- Refusing to pay the agreed fare through the platform while using threats or intimidation.
- False, malicious, or retaliatory complaints intended to punish a driver for enforcing safety rules.
- Sharing a driver's private contact details, home address, identity documents, or live location outside the legitimate trip-safety process.

## Passenger responsibilities during a trip

1. Confirm the correct vehicle and driver before entering.
2. Treat the driver professionally and follow reasonable safety instructions.
3. Wear a seat belt where provided and required.
4. Keep children and belongings safely secured.
5. Do not distract, touch, threaten, or interfere with the driver while the vehicle is moving.
6. Raise route, fare, or service concerns calmly and through the app where possible.
7. Do not ask the driver to make unsafe or unlawful manoeuvres.
8. Leave the vehicle at a safe, lawful drop-off point and take all belongings.

## Driver protections and response

- A driver may refuse to begin or continue a trip if a passenger presents a credible safety threat, subject to safe handling and applicable law.
- Drivers should not retaliate, threaten, use force except where legally justified for immediate protection, or escalate an argument.
- If safe, the driver should stop at a safe, public location, end the trip through the proper workflow, and contact TIMOVO support.
- For immediate danger, contact local emergency services. TIMOVO must not imply that app support replaces emergency responders.
- TIMOVO should provide a discreet in-app safety report, an urgent incident route, and a way to share the booking reference with support.
- If a driver reports credible violence or threats, pause new matching for the passenger while a prompt safety review takes place.
- Preserve relevant booking, communication, and incident records under the retention policy and applicable law.
- Do not expose a driver's personal phone number, home address, identity documents, or private location to the passenger.

## Fair treatment and due process

- A report is an allegation until assessed; do not publicly label or shame a passenger.
- Consider both accounts, available trip records, messages, relevant evidence, and context.
- Give the passenger an opportunity to respond where safe and appropriate.
- Use proportionate actions: education or warning for minor first incidents; temporary booking restrictions during credible safety investigations; suspension or removal for substantiated serious or repeated misconduct.
- Immediate protective restrictions may be necessary where there is a credible imminent threat; document the reason and review promptly.
- Provide an appeal route and record outcomes.
- Do not punish a passenger for making a good-faith complaint about driver misconduct.
- Apply the same standard to driver misconduct against passengers.

## Suggested passenger registration/booking acknowledgement

For new accounts, show the full policy during onboarding. Before the first booking, require an explicit acknowledgement if not already accepted.

Checkbox text:

**“I have read and agree to the TIMOVO Passenger Respect and Driver Protection Policy. I will treat drivers respectfully and will not threaten, harass, abuse, assault, intimidate, or damage their property. I understand that TIMOVO may restrict or suspend accounts for verified serious misconduct.”**

The checkbox must be unticked by default. Store the policy version and acceptance timestamp server-side. Do not require repeated acknowledgement for every booking unless the policy materially changes.

## Admin and product implementation requirements

- Add a versioned passenger-policy record and acceptance timestamp to the account/onboarding flow.
- Enforce acknowledgement server-side before the first booking; do not rely only on browser state.
- Add structured passenger-conduct incident categories: verbal abuse, threat, physical violence, harassment, discrimination, property damage, fare dispute, unsafe request, and other.
- Add an urgent safety-report flow available to drivers during an active trip.
- Provide a driver-side option to end/seek help for an unsafe trip without penalty for a justified safety cancellation.
- Support evidence upload with private storage, strict access controls, size/type validation, and retention rules.
- Keep incident review notes, action reasons, timestamps, reviewer identity, and appeal outcome in an auditable record.
- Restrict sensitive reports to trained, authorized staff.
- Do not disclose the reporting person's private details unnecessarily to the other party.
- Add passenger account status states for warning, restricted, suspended, appeal_pending, and active, with server-side booking eligibility checks.
- Ensure an account restriction cannot be bypassed by simply creating a second booking session under the same account.

## Launch and operational safeguards

- Publish the policy in plain language and make it accessible on mobile.
- Train support staff to respond to driver and passenger safety reports consistently.
- Define emergency escalation and local response procedures for each activated city.
- Do not promise 24/7 human emergency response until TIMOVO has staffed and tested it.
- Test false reports, retaliation, appeal, emergency cancellation, network loss, and evidence access.
- Do not use automatic permanent bans based only on unverified allegations or a single unreviewed rating.
- Apply relevant local law and privacy/data-protection requirements before collecting or retaining sensitive incident evidence.

**No production code, database schema, account status, or deployment was changed by creating this policy document.**
