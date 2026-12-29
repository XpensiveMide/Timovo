#!/usr/bin/env python3
"""Static regression guard for TIMOVO's signed-in driver application handoff."""
from pathlib import Path
import re
import sys

source = Path("index.html").read_text(encoding="utf-8")
checks = {
    "passenger role uses the dedicated application-entry panel": 'const applicationEntry = window.timovoAccountRole === "passenger"' in source,
    "application requires a current signed-in passenger or driver": 'if(!applicantId||!["passenger","driver"].includes(applicantRole)||!dashboardIsCurrent())' in source,
    "auth identity is rechecked before submission": "const authResult=await db.auth.getUser()" in source,
    "application is bound to the authenticated user's own driver row": bool(re.search(r'db\.from\("drivers"\)\.insert\(\{\s*id:applicantId,', source)),
    "new applications are forced pending and offline": bool(re.search(r'db\.from\("drivers"\)\.insert\(\{\s*id:applicantId,\s*verification_status:\s*"pending",\s*is_available:\s*false', source)),
    "an actual operating state and town are required": "Choose your actual operating state and town before applying." in source,
    "duplicate applications recover by refreshing the driver workspace": 'if(error.code==="23505")' in source and "await loadDriverDashboard();" in source,
    "successful submission refreshes account and driver state": bool(re.search(r'await refreshAccount\(\);\s*if\(!isApplicantContextCurrent\(\)\)return;\s*await loadDriverDashboard\(\);', source)),
    "applicant context is checked after asynchronous boundaries": "const isApplicantContextCurrent=()=>!!applicantId" in source,
    "public driver CTA opens account creation for new applicants":
        bool(re.search(r'getElementById\("publicApplyDriver"\)\.addEventListener\("click",async\(\)=>\{[\s\S]*?if\(!currentUser\)\{[\s\S]*?sessionStorage\.setItem\("timovo_driver_application_intent","1"\)[\s\S]*?setAuthMode\("signup"\)', source)),
    "public driver CTA resumes the separate application after signup": 'resumeDriverApplication=role==="passenger"&&sessionStorage.getItem("timovo_driver_application_intent")==="1"' in source,
    "public driver CTA does not route applicants into the AI guide":
        bool(re.search(r'getElementById\("publicApplyDriver"\)\.addEventListener\("click",async\(\)=>\{[\s\S]*?\}\);', source))
        and "openAi" not in source[source.find('getElementById("publicApplyDriver").addEventListener'):source.find('getElementById("publicApplyDriver").addEventListener')+2200],
} bool(re.search(r'getElementById\("publicApplyDriver"\)\.addEventListener\("click",async\(\)=>\{[\s\S]*?if\(!currentUser\)\{[\s\S]*?sessionStorage\.setItem\("timovo_driver_application_intent","1"\)[\s\S]*?setAuthMode\("signup"\)', source)),
    "public driver CTA resumes the separate application after signup": 'resumeDriverApplication=role==="passenger"&&sessionStorage.getItem("timovo_driver_application_intent")==="1"' in source,
    "public driver CTA does not route applicants into the AI guide": bool(re.search(r'getElementById\("publicApplyDriver"\)\.addEventListener\("click",async\(\)=>\{[\s\S]*?\}\);', source)) and "openAi" not in source[source.find('getElementById("publicApplyDriver").addEventListener'):source.find('getElementById("publicApplyDriver").addEventListener')+2200],
failed = [name for name, ok in checks.items() if not ok]
for name, ok in checks.items():
    print(("PASS" if ok else "FAIL") + " — " + name)
print(f"\n{len(checks)-len(failed)}/{len(checks)} driver application source checks passed")
if failed:
    sys.exit(1)
