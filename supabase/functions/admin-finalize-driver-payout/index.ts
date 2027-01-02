import { createClient } from "npm:@supabase/supabase-js@2";
const allowedOrigin=(origin:string)=>origin==="https://timovo.pages.dev"||/^https:\/\/[a-z0-9-]+\.timovo\.pages\.dev$/.test(origin);
function reply(body:unknown,status=200,origin=""){const headers=new Headers({"Content-Type":"application/json","Cache-Control":"no-store",Vary:"Origin"});if(allowedOrigin(origin))headers.set("Access-Control-Allow-Origin",origin);headers.set("Access-Control-Allow-Headers","authorization, x-client-info, apikey, content-type");headers.set("Access-Control-Allow-Methods","POST, OPTIONS");return new Response(JSON.stringify(body),{status,headers});}
Deno.serve(async(req:Request)=>{
 const origin=req.headers.get("origin")??"";
 if(req.method==="OPTIONS"){if(origin&&!allowedOrigin(origin))return new Response("Forbidden",{status:403});return new Response(null,{status:204,headers:{...(allowedOrigin(origin)?{"Access-Control-Allow-Origin":origin}:{}),"Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS",Vary:"Origin"}});}
 if(req.method!=="POST")return reply({error:"Method not allowed"},405,origin);if(origin&&!allowedOrigin(origin))return reply({error:"Origin not allowed"},403,origin);
 const raw=await req.text();if(new TextEncoder().encode(raw).byteLength>1024)return reply({error:"Request too large"},413,origin);
 let body:Record<string,unknown>;try{const p=JSON.parse(raw);if(!p||typeof p!=="object"||Array.isArray(p))throw 0;body=p;}catch{return reply({error:"Invalid request"},400,origin);}
 const transferId=String(body.transferId??"");const otp=String(body.otp??"").trim();
 if(!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(transferId)||!/^\d{6}$/.test(otp))return reply({error:"A valid transfer ID and six-digit OTP are required"},400,origin);
 const token=(req.headers.get("Authorization")??"").match(/^Bearer\s+(.+)$/i)?.[1];const url=Deno.env.get("SUPABASE_URL"),anon=Deno.env.get("SUPABASE_ANON_KEY"),service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY"),paystack=Deno.env.get("PAYSTACK_SECRET_KEY");
 if(!token||!url||!anon||!service)return reply({error:"Sign in required or payout service unavailable"},401,origin);if(!paystack)return reply({error:"Paystack transfer service is not configured"},503,origin);if(!/^sk_(test|live)_/.test(paystack))return reply({error:"Paystack transfer key configuration is invalid"},503,origin);if(paystack.startsWith("sk_live_")&&(Deno.env.get("PAYSTACK_ALLOW_LIVE_PAYMENTS")!=="true"||Deno.env.get("PAYSTACK_ALLOW_LIVE_PAYOUTS")!=="true"))return reply({error:"Live driver payouts are locked until explicit launch approval. No transfer was finalized."},503,origin);
 const user=createClient(url,anon,{global:{headers:{Authorization:`Bearer ${token}`}},auth:{persistSession:false,autoRefreshToken:false}});
 const {data:authData,error:authError}=await user.auth.getUser(token);if(authError||!authData.user)return reply({error:"Session could not be verified"},401,origin);
 const {data:sessionOk,error:sessionError}=await user.rpc("timovo_validate_active_session");if(sessionError||sessionOk!==true)return reply({error:"Sign in again on this device"},401,origin);
 const {data:queue,error:queueError}=await user.rpc("admin_list_driver_payout_transfers",{p_limit:200});
 if(queueError||!Array.isArray(queue))return reply({error:"Administrator MFA is required"},403,origin);
 const row=queue.find((item:Record<string,unknown>)=>item.id===transferId);
 if(!row||row.status!=="otp"||!row.provider_transfer_code)return reply({error:"This transfer is not awaiting OTP approval"},409,origin);
 const admin=createClient(url,service,{auth:{persistSession:false,autoRefreshToken:false}});
 const {data:transferSnapshot,error:snapshotError}=await admin.from("driver_payout_transfers").select("recipient_code_snapshot").eq("id",transferId).maybeSingle();
 const recipientCodeSnapshot=String(transferSnapshot?.recipient_code_snapshot??"");
 if(snapshotError||!/^RCP_[A-Za-z0-9]+$/.test(recipientCodeSnapshot))return reply({error:"Original payout recipient snapshot is unavailable. Escalate for manual reconciliation."},409,origin);
 const finalize=await fetch("https://api.paystack.co/transfer/finalize_transfer",{method:"POST",headers:{Authorization:`Bearer ${paystack}`,"Content-Type":"application/json"},body:JSON.stringify({transfer_code:row.provider_transfer_code,otp}),signal:AbortSignal.timeout(12000)}).catch(()=>null);
 if(!finalize)return reply({error:"Paystack did not respond. Check the transfer status before retrying."},202,origin);
 const finalized=await finalize.json().catch(()=>({}));
 if(!finalize.ok||finalized.status!==true)return reply({error:"Paystack did not accept the OTP. Check the code and try again if it is still valid.",providerMessage:String(finalized.message??"OTP approval failed")},422,origin);
 const verify=await fetch(`https://api.paystack.co/transfer/verify/${encodeURIComponent(String(row.reference))}`,{headers:{Authorization:`Bearer ${paystack}`},signal:AbortSignal.timeout(10000)}).catch(()=>null);
 if(!verify)return reply({status:"otp",message:"OTP accepted but transfer verification timed out. No paid status was recorded."},202,origin);
 const result=await verify.json().catch(()=>({}));const tx=result.data;
 const expectedDomain=paystack.startsWith("sk_live_")?"live":"test";
 if(!verify.ok||result.status!==true||tx?.reference!==row.reference||Number(tx?.amount)!==Number(row.amount_kobo)||tx?.currency!=="NGN"||tx?.recipient?.recipient_code!==recipientCodeSnapshot||(tx?.domain&&tx.domain!==expectedDomain))
  return reply({status:"otp",message:"Paystack verification did not match the expected transfer. No paid status was recorded; manual reconciliation is required."},202,origin);
 const status=String(tx?.status??"").toLowerCase();if(!["pending","success","failed","reversed"].includes(status))return reply({status:"otp",message:"Transfer remains pending verification."},202,origin);
 const {error:recordError}=await admin.rpc("record_paystack_driver_transfer_event",{p_reference:row.reference,p_status:status,p_transfer_code:String(tx?.transfer_code??row.provider_transfer_code),p_verified_at:["success","failed","reversed"].includes(status)?new Date().toISOString():null,p_failure_reason:status==="failed"?String(tx?.failures?.message??"Transfer failed"):null});
 if(recordError)return reply({status:"otp",message:"Transfer verification succeeded but reconciliation failed. No paid status was recorded."},202,origin);
 const {data:storedState,error:storedStateError}=await admin.from("driver_payout_transfers").select("status").eq("reference",row.reference).maybeSingle();
 if(storedStateError||!storedState)return reply({status:"otp",message:"Paystack was verified but TIMOVO could not confirm the saved state. Manual review is required."},202,origin);
 if(storedState.status!==status)return reply({status:storedState.status,providerStatus:status,reconciliationRequired:true,message:"Paystack's verified status conflicts with TIMOVO's protected transfer state. Manual review is required; do not retry the payout."},409,origin);
 return reply({status,reference:row.reference,message:status==="success"?"Paystack verified successful payout.":status==="pending"?"OTP approved; transfer is processing.":"Paystack reports "+status+"."},200,origin);
});