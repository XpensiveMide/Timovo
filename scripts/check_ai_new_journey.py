from pathlib import Path
import re

api = Path("functions/api/ai/chat.js").read_text()
page = Path("index.html").read_text()

pattern = re.compile(r"\\b(?:new|another|different|separate)\\s+(?:trip|ride|journey|booking)\\b|\\bstart\\s+(?:a\\s+)?new\\s+(?:trip|ride|journey)\\b", re.I)
for phrase in ("new trip from Akure to Lagos", "another ride", "different journey", "start a new booking"):
    assert pattern.search(phrase), f"New-journey phrase was not detected: {phrase}"
for phrase in ("continue", "change my pickup", "tomorrow at 8am"):
    assert not pattern.search(phrase), f"Existing journey follow-up was misclassified: {phrase}"

assert "const bookingContext = startsNewJourney ? null : suppliedBookingContext;" in api
assert "starts_new_journey: startsNewJourney" in api
assert "if(payload.starts_new_journey===true)" in page
for field in ('"pickup"', '"destination"', '"scheduledAt"', '"state"', '"destinationState"'):
    assert f'document.getElementById({field}).value=""' in page, f"Stale field is not cleared: {field}"

print("PASS: new journeys cannot inherit the previous AI draft; ordinary follow-ups preserve context.")
