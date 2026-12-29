-- Run after the core controls migration and expiry migration in a disposable database.
do $$
begin
 if private.timovo_compliance_evidence_current('insurance_liability','{"status":"approved"}') then
  raise exception 'Missing insurance expiry must fail closed';
 end if;
 if private.timovo_compliance_evidence_current('vehicle_roadworthiness','{"status":"approved","valid_until":"2000-01-01"}') then
  raise exception 'Expired roadworthiness must fail closed';
 end if;
 if private.timovo_compliance_evidence_current('insurance_liability','{"status":"approved","valid_until":"not-a-date"}') then
  raise exception 'Malformed expiry must fail closed';
 end if;
 if not private.timovo_compliance_evidence_current('insurance_liability','{"status":"approved","valid_until":"2999-12-31"}') then
  raise exception 'Future expiry must pass';
 end if;
 if not private.timovo_compliance_evidence_current('legal_authority','{"status":"not_required"}') then
  raise exception 'Documented exemption remains governed by existing gate';
 end if;
end;
$$;
