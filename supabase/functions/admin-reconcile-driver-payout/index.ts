import { createClient } from "npm:@supabase/supabase-js@2";

const allowedOrigin=(origin:string)=>origin==="https://timovo.pages.dev"||/^https:\/\/[a-z0-9-]+\.timovo\.pages\.dev$/.test(origin);
function reply(body:unknown,status=200,origin=""){
 const headers=new Headers({"Content-Type":"application/json","Cache-Control":"no-store",Vary:"Origin"});
 if(allowedOrigin(origin))headers.set("Access-Control-Allow-Origin",origin);
 headers.set("Access-Control-Allow-Headers","authorization, x-client-info, apikey, content-type");
 headers.set("Access-Control-Allow-Methods","POST, OPTIONS");
 return new Response(JSON.stringify(body),{status,headers});
}

Deno.serve(async(req:Request)=>{
 const origin=req.headers.get("origin")??"";
 if(req.method==="OPTIONS"){
  if(origin&&!allowedOrigin(origin))return new Response("Forbidden",{status:403});
  return new Response(null,{status:204,headers:{...(allowedOrigin(origin)?{"Access-Control-Allow-Origin":origin}:{}),"Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS",Vary:"Origin"}});
 }
 if(req.method!=="POST")return reply({error:"Method not allowed"},405,origin);
 if(origin&&!allowedOrigin(origin))return reply({error:"Origin not allowed"},403,origin);
 const raw=await req.text();
 if(new TextEncoder().encode(raw).byteLength>1024)return reply({error:"Request too large"},413,origin);
 let body:Record<string,unknown>;
 try{const parsed=JSON.parse(raw);if(!parsed||typeof parsed!=="object"||Array.isArray(parsed))throw 0;body=parsed;}catch{return reply({error:"Invalid request"},400,origin);}
 const transferId=String(body.transferId??"");
 if(!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(transferId))return reply({error:"Valid transfer ID required"},400,origin);

 const token=(req.headers.get("Authorization")??"").match(/^Bearer\s+(.+)$/i)?.[1];
 const url=Deno.env.get("SUPABASE_URL"),anon=Deno.env.get("SUPABASE_ANON_KEY"),service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY"),paystack=Deno.env.get("PAYSTACK_SECRET_KEY");
 if(!token||!url||!anon||!service)return reply({error:"Sign in required or reconciliation service unavailable"},401,origin);
 if(!paystack)return reply({error:"Paystack verification is not configured. No transfer was initiated."},503,origin);

 const user=createClient(url,anon,{global:{headers:{Authorization:`Bearer ${token}`}},auth:{persistSession:false,autoRefreshToken:false}});
 const {data:authData,error:authError}=await user.auth.getUser(token);
 if(authError||!authData.user)return reply({error:"Session could not be verified"},401,origin);
 const {data:sessionOk,error:sessionError}=await user.rpc("timovo_validate_active_session");
 if(sessionError||sessionOk!==true)return reply({error:"Sign in again on this device"},401,origin);
 // This read RPC independently enforces administrator role, active session and MFA (aal2).
 const {data:visibleTransfers,error:adminError}=await user.rpc("admin_list_driver_payout_transfers",{p_limit:200});
 if(adminError||!Array.isArray(visibleTransfers))return reply({error:"Administrator MFA is required to reconcile payouts"},403,origin);
 const visible=visibleTransfers.find((item:Record<string,unknown>)=>item.id===transferId);
 if(!visible)return reply({error:"Transfer is not visible to this administrator"},404,origin);
 if(!["initiating","pending"].includes(String(visible.status)))return reply({error:"Only an unresolved initiating or pending transfer can be reconciled"},409,origin);

 const admin=createClient(url,service,{auth:{persistSession:false,autoRefreshToken:false}});
 const {data:transfer,error:transferError}=await admin.from("driver_payout_transfers")
  .select("id,reference,amount_kobo,currency,status,purpose,driver_id,recipient_code_snapshot")
  .eq("id",transferId).maybeSingle();
 if(transferError||!transfer||!["initiating","pending"].includes(transfer.status)||transfer.currency!=="NGN")return reply({error:"Transfer is no longer eligible for read-only reconciliation"},409,origin);
 const recipientCodeSnapshot=String(transfer.recipient_code_snapshot??"");
 if(!/^RCP_[A-Za-z0-9]+$/.test(recipientCodeSnapshot))return reply({error:"Original payout recipient snapshot is unavailable. Escalate for manual reconciliation; do not initiate another transfer."},409,origin);

 // This endpoint is deliberately read-only against Paystack: GET verify only.
 // It must never POST /transfer or create a replacement transfer.
 const verifyResponse=await fetch(`https://api.paystack.co/transfer/verify/${encodeURIComponent(transfer.reference)}`,{
  method:"GET",headers:{Authorization:`Bearer ${paystack}`},signal:AbortSignal.timeout(10000)
 }).catch(()=>null);
 if(!verifyResponse)return reply({status:"initiating",message:"Paystack verification timed out. The original reference remains locked; check Paystack manually. Do not initiate another transfer."},202,origin);
 const verified=await verifyResponse.json().catch(()=>({}));
 const tx=verified.data;
 const expectedDomain=paystack.startsWith("sk_live_")?"live":"test";
 if(!verifyResponse.ok||verified.status!==true||tx?.reference!==transfer.reference||Number(tx?.amount)!==Number(transfer.amount_kobo)||tx?.currency!=="NGN"||tx?.recipient?.recipient_code!==recipientCodeSnapshot||(tx?.domain&&tx.domain!==expectedDomain)){
  return reply({status:"initiating",message:"Paystack has not returned a verifiable matching transfer. The original reference remains locked for manual reconciliation; do not initiate another transfer."},202,origin);
 }
 const providerStatus=String(tx?.status??"").toLowerCase();
 if(!["pending","otp","success","failed","reversed"].includes(providerStatus)){
  return reply({status:"initiating",message:"Paystack returned a status requiring manual review. No payment status was changed."},202,origin);
 }
 const {error:recordError}=await admin.rpc("record_paystack_driver_transfer_event",{
  p_reference:transfer.reference,p_status:providerStatus,
  p_transfer_code:String(tx?.transfer_code??""),
  p_verified_at:["success","failed","reversed"].includes(providerStatus)?new Date().toISOString():null,
  p_failure_reason:providerStatus==="failed"?String(tx?.failures?.message??"Transfer failed"):null
 });
 if(recordError)return reply({status:"initiating",message:"Paystack was checked, but TIMOVO could not save the verified result. The original reference remains locked; reconcile it manually before any retry."},202,origin);
 const {data:storedState,error:storedStateError}=await admin.from("driver_payout_transfers").select("status").eq("reference",transfer.reference).maybeSingle();
 if(storedStateError||!storedState)return reply({status:"initiating",message:"Paystack was verified but TIMOVO could not confirm the saved state. The reference remains locked for manual review."},202,origin);
 if(storedState.status!==providerStatus)return reply({status:storedState.status,providerStatus,reconciliationRequired:true,message:"Paystack's verified status conflicts with TIMOVO's protected transfer state. Manual review is required; do not initiate another transfer."},409,origin);
 return reply({status:providerStatus,reference:transfer.reference,amountKobo:transfer.amount_kobo,
  message:providerStatus==="success"?"Paystack verified this transfer as successful.":
   providerStatus==="otp"?"Paystack requires administrator OTP approval.":
   providerStatus==="pending"?"Paystack confirms the transfer is still pending.":
   `Paystack verified the transfer as ${providerStatus}; no paid status was recorded.`},200,origin);
});
