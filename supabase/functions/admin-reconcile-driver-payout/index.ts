import { createClient } from "npm:@supabase/supabase-js@2";
import { getPaystackKeyMode } from "../_shared/paystack-mode.ts";
import { matchesPaystackTransferIdentity } from "../_shared/paystack-transfer-identity.ts";

const allowedOrigin=(origin:string)=>origin==="https://timovo.pages.dev"||/^https:\/\/[a-z0-9-]+\.timovo\.pages\.dev$/.test(origin);
function reply(body:unknown,status=200,origin=""){
  const headers=new Headers({"Content-Type":"application/json","Cache-Control":"no-store",Vary:"Origin"});
  if(allowedOrigin(origin))headers.set("Access-Control-Allow-Origin",origin);
  headers.set("Access-Control-Allow-Headers","authorization, x-client-info, apikey, content-type");
  headers.set("Access-Control-Allow-Methods","POST, OPTIONS");
  return new Response(JSON.stringify(body),{status,headers});
}
const validUuid=(value:unknown):value is string=>typeof value==="string"&&/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(value);

Deno.serve(async(req:Request)=>{
  const origin=req.headers.get("origin")??"";
  if(req.method==="OPTIONS"){
    if(origin&&!allowedOrigin(origin))return new Response("Forbidden",{status:403});
    return new Response(null,{status:204,headers:{...(allowedOrigin(origin)?{"Access-Control-Allow-Origin":origin}:{}),"Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS",Vary:"Origin"}});
  }
  if(req.method!=="POST")return reply({error:"Method not allowed"},405,origin);
  if(origin&&!allowedOrigin(origin))return reply({error:"Origin not allowed"},403,origin);
  const raw=await req.text();
  if(new TextEncoder().encode(raw).byteLength>512)return reply({error:"Request too large"},413,origin);
  let body:Record<string,unknown>;
  try{const parsed=JSON.parse(raw);if(!parsed||typeof parsed!=="object"||Array.isArray(parsed))throw new Error();body=parsed;}catch{return reply({error:"Invalid request"},400,origin);}
  const transferId=String(body.transferId??"");
  if(!validUuid(transferId))return reply({error:"A valid transfer ID is required"},400,origin);

  const token=(req.headers.get("Authorization")??"").match(/^Bearer\\s+(.+)$/i)?.[1];
  const url=Deno.env.get("SUPABASE_URL"),anon=Deno.env.get("SUPABASE_ANON_KEY"),service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY"),paystack=Deno.env.get("PAYSTACK_SECRET_KEY");
  if(!token||!url||!anon||!service)return reply({error:"Sign in required or payout service unavailable"},401,origin);
  const keyMode=getPaystackKeyMode(paystack);
  if(keyMode!=="test")return reply({error:"Driver payout reconciliation is restricted to Paystack test mode."},503,origin);

  const user=createClient(url,anon,{global:{headers:{Authorization:`Bearer ${token}`}},auth:{persistSession:false,autoRefreshToken:false}});
  const {data:authData,error:authError}=await user.auth.getUser(token);
  if(authError||!authData.user)return reply({error:"Session could not be verified"},401,origin);
  const {data:sessionOk,error:sessionError}=await user.rpc("timovo_validate_active_session");
  if(sessionError||sessionOk!==true)return reply({error:"Sign in again on this device"},401,origin);
  const {data:queue,error:queueError}=await user.rpc("admin_list_driver_payout_transfers",{p_limit:200});
  if(queueError||!Array.isArray(queue))return reply({error:"Administrator MFA is required"},403,origin);
  const visible=queue.find((item:Record<string,unknown>)=>item.id===transferId);
  if(!visible||visible.status!=="initiating")return reply({error:"Only a locked transfer can be reconciled"},409,origin);

  const admin=createClient(url,service,{auth:{persistSession:false,autoRefreshToken:false}});
  const {data:transfer,error:transferError}=await admin.from("driver_payout_transfers")
    .select("id,reference,amount_kobo,currency,status,driver_id,provider_transfer_code")
    .eq("id",transferId).maybeSingle();
  if(transferError||!transfer||transfer.status!=="initiating"||typeof transfer.provider_transfer_code!=="string"||!transfer.provider_transfer_code.trim())
    return reply({error:"Authoritative transfer is not locked for reconciliation"},409,origin);
  const amountKobo=Number(transfer.amount_kobo);
  if(!Number.isSafeInteger(amountKobo)||amountKobo<=0||transfer.currency!=="NGN"||!transfer.reference?.trim())
    return reply({error:"Transfer snapshot is incomplete"},409,origin);
  const {data:recipient,error:recipientError}=await admin.from("driver_payout_recipients")
    .select("recipient_code,status,currency").eq("driver_id",transfer.driver_id).eq("provider","paystack").maybeSingle();
  if(recipientError||!recipient||recipient.status!=="active"||recipient.currency!=="NGN"||typeof recipient.recipient_code!=="string"||!recipient.recipient_code.trim())
    return reply({error:"Verified NGN Paystack payout recipient is unavailable"},409,origin);

  const response=await fetch(`https://api.paystack.co/transfer/verify/${encodeURIComponent(transfer.reference)}`,{
    headers:{Authorization:`Bearer ${paystack}`},signal:AbortSignal.timeout(10000),
  }).catch(()=>null);
  if(!response)return reply({status:"initiating",message:"Paystack verification timed out. The transfer remains locked; retry reconciliation later."},202,origin);
  const verified=await response.json().catch(()=>({}));
  if(!response.ok||!matchesPaystackTransferIdentity(verified,{
    reference:transfer.reference,amountKobo,recipientCode:recipient.recipient_code,transferCode:transfer.provider_transfer_code,keyMode,
  }))return reply({status:"initiating",message:"Provider identity could not be verified. The transfer remains locked for manual investigation."},202,origin);

  const tx=verified.data as Record<string,unknown>;
  const status=String(tx.status??"").toLowerCase();
  if(!["pending","otp","success","failed","reversed","rejected"].includes(status))
    return reply({status:"initiating",message:"Paystack returned an unknown status. The transfer remains locked."},202,origin);
  const {error:recordError}=await admin.rpc("record_paystack_driver_transfer_event",{
    p_reference:transfer.reference,p_status:status,p_transfer_code:transfer.provider_transfer_code,
    p_verified_at:["success","failed","reversed","rejected"].includes(status)?new Date().toISOString():null,
    p_failure_reason:["failed","rejected"].includes(status)?String((tx.failures as Record<string,unknown>|undefined)?.message??"Transfer failed").slice(0,500):null,
  });
  if(recordError)return reply({status:"initiating",message:"Provider status was verified but recording failed. The transfer remains locked for reconciliation."},202,origin);
  return reply({status,reference:transfer.reference,message:status==="otp"?"Paystack confirms the transfer is still awaiting OTP. You may safely retry OTP approval.":status==="success"?"Paystack confirms successful payout.":"Paystack reports "+status+"."},200,origin);
});
