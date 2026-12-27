from pathlib import Path

source = Path("index.html").read_text(encoding="utf-8")

def require(fragment: str, description: str) -> None:
    if fragment not in source:
        raise SystemExit(f"FAIL: {description}")
    print(f"PASS: {description}")

require('db.auth.signUp({email,password,options:{data:{full_name:fullName', "registration uses Supabase Auth with normalized email and full name")
require('db.auth.signInWithPassword({email,password})', "email login uses Supabase password authentication")
require('db.auth.resend({type:"signup",email})', "unconfirmed accounts can request a new confirmation email")
require('db.auth.resetPasswordForEmail(email,{redirectTo:timovoAuthRedirectUrl()})', "password reset uses the platform-appropriate callback")
require('function timovoAuthRedirectUrl(){return window.Capacitor?.isNativePlatform?.() ? "com.timovo.app://auth/callback" : window.location.origin;}', "native authentication returns to the installed TIMOVO app while web authentication stays on the current origin")
require('db.auth.onAuthStateChange((event,session)=>{', "auth lifecycle events are observed")
require('event==="PASSWORD_RECOVERY"', "password recovery opens the protected password update flow")
require('db.auth.getUser()', "password update verifies the active recovery identity")
require('db.auth.updateUser({password})', "password update uses the authenticated recovery session")
require('await timovoKeepOnlyCurrentSession()', "login and recovery secure the single active session")
require('role==="passenger"&&!resumeDriverApplication)resumePendingAiJourney()', "driver application intent takes priority over passenger AI journey restoration")
require('applicationEntry.classList.remove("hidden")', "driver application intent restores the application entry")
require('currentUser?.id===uploadUserId', "profile photo upload is bound to the initiating account")
require('const savedAvatar=currentProfileAvatarUrl||fallbackAvatar', "profile details are sourced from the persisted profile avatar")
print("PASS: TIMOVO account and authentication reliability contract checks")
