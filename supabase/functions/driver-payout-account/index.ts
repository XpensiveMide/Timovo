import { getPaystackKeyMode, livePaystackMutationsAllowed, paystackDomainMatches } from "../_shared/paystack-mode.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const allowedOrigin = (origin: string) => origin === "https://timovo.pages.dev" ||
  /^https:\/\/[a-z0-9-]+\.timovo\.pages\.dev$/.test(origin);
function response(body: unknown, status = 200, origin = "") {
  const headers = new Headers({ "Content-Type":"application/json", "Cache-Control":"no-store", Vary:"Origin" });
  if (allowedOrigin(origin)) headers.set("Access-Control-Allow-Origin", origin);
  headers.set("Access-Control-Allow-Headers","authorization, x-client-info, apikey, content-type");
  headers.set("Access-Control-Allow-Methods","POST, OPTIONS");
  return new Response(JSON.stringify(body),{status,headers});
}
function normalizedName(value: string) {
  return value.normalize("NFKC").toLowerCase().replace(/[^a-z0-9 ]/g," ").replace(/\s+/g," ").trim();
}
function comparableName(value: string) {
  return normalizedName(value).split(" ").filter(Boolean).sort().join(" ");
}
Deno.serve(async (req: Request) => {
  const origin=req.headers.get("origin")??"";
  if(req.method==="OPTIONS") {
    if(origin&&!allowedOrigin(origin)) return new Response("Forbidden",{status:403});
    return new Response(null,{status:204,headers:{
      ...(allowedOrigin(origin)?{"Access-Control-Allow-Origin":origin}:{}),
      "Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type",
      "Access-Control-Allow-Methods":"POST, OPTIONS",Vary:"Origin"}});
  }
  if(req.method!=="POST") return response({error:"Method not allowed"},405,origin);
  if(origin&&!allowedOrigin(origin)) return response({error:"Origin not allowed"},403,origin);
  const raw=await req.text();
  if(new TextEncoder().encode(raw).byteLength>2048) return response({error:"Request too large"},413,origin);
  let body:Record<string,unknown>;
  try { const parsed=JSON.parse(raw); if(!parsed||typeof parsed!=="object"||Array.isArray(parsed)) throw 0; body=parsed; }
  catch { return response({error:"Invalid request"},400,origin); }
  const account=String(body.accountNumber??"").replace(/\s/g,"");
  const bankCode=String(body.bankCode??"").trim();
  const action=String(body.action??"");
  if(!["banks","resolve","register"].includes(action)) return response({error:"Invalid action"},400,origin);
  if(action!=="banks"&&(!/^\d{10}$/.test(account)||!/^[A-Za-z0-9_-]{2,20}$/.test(bankCode))) return response({error:"Enter a valid 10-digit Nigerian account number and bank code"},400,origin);
  const bearer=req.headers.get("Authorization")??"";
  const token=bearer.match(/^Bearer\s+(.+)$/i)?.[1];
  const url=Deno.env.get("SUPABASE_URL"),anon=Deno.env.get("SUPABASE_ANON_KEY"),serviceKey=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if(!token||!url||!anon||!serviceKey) return response({error:"Sign in required or payout service unavailable"},401,origin);
  const userClient=createClient(url,anon,{global:{headers:{Authorization:`Bearer ${token}`}},auth:{persistSession:false,autoRefreshToken:false}});
  const {data:authData,error:authError}=await userClient.auth.getUser(token);
  const userId=authData.user?.id;
  if(authError||!userId) return response({error:"Session could not be verified"},401,origin);
  const {data:sessionOk,error:sessionError}=await userClient.rpc("timovo_validate_active_session");
  if(sessionError||sessionOk!==true) return response({error:"Sign in again on this device"},401,origin);
  const admin=createClient(url,serviceKey,{auth:{persistSession:false,autoRefreshToken:false}});
  const {data:driver,error:driverError}=await admin.from("drivers").select("id,verification_status").eq("id",userId).maybeSingle();
  if(driverError||!driver||driver.verification_status!=="approved") return response({error:"Only approved drivers can register a payout account"},403,origin);
  const paystackKey=Deno.env.get("PAYSTACK_SECRET_KEY");
  if(!paystackKey) return response({error:"Paystack payout service is not configured. No bank details were saved."},503,origin);
  const keyMode=getPaystackKeyMode(paystackKey);
  if(!keyMode) return response({error:"Paystack key mode is invalid. No bank details were saved."},503,origin);
  if(action==="register"&&!livePaystackMutationsAllowed(keyMode,Deno.env.get("PAYSTACK_ALLOW_LIVE_PAYMENTS"))) return response({error:"Live Paystack recipient registration is disabled."},503,origin);
  const headers={Authorization:`Bearer ${paystackKey}`,"Content-Type":"application/json"};
  if(action==="banks"){
    const banksResponse=await fetch("https://api.paystack.co/bank?currency=NGN&perPage=100",{headers:{Authorization:`Bearer ${paystackKey}`},signal:AbortSignal.timeout(10000)});
    const banksData=await banksResponse.json().catch(()=>({}));
    if(!banksResponse.ok||banksData.status!==true||!Array.isArray(banksData.data)) return response({error:"Bank list is temporarily unavailable"},502,origin);
    return response({banks:banksData.data.filter((b:Record<string,unknown>)=>b.active!==false&&b.code&&b.name).map((b:Record<string,unknown>)=>({code:String(b.code),name:String(b.name)}))},200,origin);
  }
  const resolveUrl=new URL("https://api.paystack.co/bank/resolve");
  resolveUrl.searchParams.set("account_number",account);
  resolveUrl.searchParams.set("bank_code",bankCode);
  const resolvedResponse=await fetch(resolveUrl,{headers:{Authorization:`Bearer ${paystackKey}`},signal:AbortSignal.timeout(10000)});
  const resolved=await resolvedResponse.json().catch(()=>({}));
  if(!resolvedResponse.ok||resolved.status!==true||!resolved.data?.account_name||String(resolved.data.account_number??"").replace(/\D/g,"")!==account) {
    return response({error:"The bank could not verify those account details. Check the bank and account number."},422,origin);
  }
  const accountName=String(resolved.data.account_name).trim();
  const {data:profile,error:profileError}=await admin.from("profiles").select("full_name").eq("id",userId).maybeSingle();
  if(profileError||!profile?.full_name||comparableName(String(profile.full_name))!==comparableName(accountName)) {
    return response({error:"The bank account name must match the name on your TIMOVO profile. Update your profile through the approved identity process or contact support if your bank uses a different legal-name format. No payout account was saved."},409,origin);
  }
  if(action==="resolve") return response({status:"account_resolved",accountName,bankCode,accountNumberLast4:account.slice(-4),message:"The bank account name matches your TIMOVO profile. Confirm the account is yours before registration."},200,origin);
  const confirmed=String(body.confirmAccountName??"").trim();
  if(body.confirmed!==true||comparableName(confirmed)!==comparableName(accountName)) {
    return response({error:"Confirm the exact account name returned by the bank before saving this payout account."},409,origin);
  }
  const recipientResponse=await fetch("https://api.paystack.co/transferrecipient",{method:"POST",headers,body:JSON.stringify({
    type:"nuban",name:accountName,account_number:account,bank_code:bankCode,currency:"NGN",
    description:`TIMOVO driver payout recipient ${userId}`
  }),signal:AbortSignal.timeout(10000)});
  const recipient=await recipientResponse.json().catch(()=>({}));
  const recipientCode=String(recipient.data?.recipient_code??"");
  const details=recipient.data?.details??{};
  if(!recipientResponse.ok||recipient.status!==true||!/^RCP_[A-Za-z0-9]+$/.test(recipientCode)||
    String(details.account_number??"").replace(/\D/g,"").slice(-4)!==account.slice(-4)||
    normalizedName(String(details.account_name??details.accountName??accountName))!==normalizedName(accountName)) {
    return response({error:"Paystack could not confirm the transfer recipient. No payout account was saved."},502,origin);
  }
  const {error:storeError}=await admin.rpc("store_paystack_driver_recipient",{
    p_driver_id:userId,p_recipient_code:recipientCode,p_bank_code:bankCode,
    p_bank_name:String(details.bank_name??"").slice(0,100),p_account_name:accountName,
    p_account_number_last4:account.slice(-4)
  });
  if(storeError) return response({error:"The verified recipient could not be securely saved. Contact TIMOVO support."},500,origin);
  return response({status:"recipient_registered",bankName:String(details.bank_name??""),
    accountName,accountNumberLast4:account.slice(-4),message:"Payout recipient registered. No money has been sent."},200,origin);
});