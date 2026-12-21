from pathlib import Path

source = Path("index.html").read_text(encoding="utf-8")

def require(fragment: str, description: str) -> None:
    if fragment not in source:
        raise SystemExit(f"FAIL: {description}")
    print(f"PASS: {description}")

require("Your journeys, passenger benefits and support in one calm workspace.", "account introduction")
require('id="communicationSettingsPanel"', "communication preferences remain inside account")
require('id="privacyControlsPanel"', "privacy and data controls remain inside account")
require('id="safetySupportPanel"', "safety and assistance remain inside account")
require('id="notificationPanel"', "notifications remain inside account")
require('id="trustedContactsCard"', "trusted contacts remain in account safety area")
require('["Journeys & AI",[', "passenger journey and AI group")
require('["Passenger benefits",[', "passenger benefits group")
require('["Safety & assistance",[', "safety and assistance group")
require('["Account & preferences",[', "account preferences group")
require('["Profile & preferences","Your personal account settings","profilePanel"],\n    ["Communication settings","Choose optional messages","communicationSettingsPanel"],\n    ["Privacy & security","Manage your data and account","privacyControlsPanel"]', "driver receives communication and privacy account controls")
require('["Account settings","Profile and preferences","profilePanel"],\n    ["Communication preferences","Manage optional messages","communicationSettingsPanel"],\n    ["Privacy & data","Manage personal data and account requests","privacyControlsPanel"]', "administrator account preferences are role-routed")
require(' await loadCommunicationPreferences();\n if(!isCurrentAccount())return;\n if(role==="passenger")', "communication preferences load for every verified account role")
require('setHidden(document.getElementById("trustedContactsCard"),role==="admin");', "trusted contacts available to passengers and drivers only")
require('const role=admin?"admin":driver?"driver":"passenger";', "role is determined from protected account records")
print("PASS: unified role-based account regression checks")
