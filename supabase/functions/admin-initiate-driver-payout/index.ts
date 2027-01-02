import { createClient } from "npm:@supabase/supabase-js@2";
const allowedOrigin=(origin:string)=>origin==="https://timovo.pages.dev"||/^https:\/\/[a-z0-9-]+\.timovo\.pages\.dev$/.test(origin);
function reply(body:unknown,status=200,origin=""){const headers=new Headers({"Content-Type":"application/json","Cache-Control":"no-store",Vary:"Origin"});if(allowedOrigin(origin))headers.set("Access-Control-Allow-Origin",origin);headers.set("Access-Control-Allow-Headers","authorization, x-client-info, apikey, content-type");headers.set("Access-Control-Allow-Methods","POST, OPTIONS");return new Response(JSON.stringify(body),{status,headers});}
Deno.serve(async(req:Request)=>{
 const origin=req.headers.get("origin")??"";
 if(req.method==="OPTIONS"){if(origin&&!allowedOrigin(origin))return new Response("Forbidden",{status:403});return new Response(null,{status:204,headers:{...(allowedOrigin(origin)?{"Access-Control-Allow-Origin":origin}:{}),"Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS",Vary:"Origin"}});}
 if(req.method!=="POST")return reply({error:"Method not allowed"},405,origin);
 if(origin&&!allowedOrigin(origin))return reply({error:"Origin not allowed"},403,origin);
 const raw=await req.text();if(new TextEncoder().encode(raw).byteLength>1024)return reply({error:"Request too large"},413,origin);
 let body:Record<string,unknown>;try{const p=JSON.parse(raw);if(!p||typeof p!=="object"||Array.isArray(p))throw 0;body=p;}catch{return reply({error:"Invalid request"},400,origin);}
 const transferId=String(body.transferId??"");if(!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(transferId))return reply({error:"Valid transfer ID required"},400,origin);
 const token=(req.headers.get("Authorization")??"").match(/^Bearer\s+(.+)$/i)?.[1];const url=Deno.env.get("SUPABASE_URL"),anon=Deno.env.get("SUPABASE_ANON_KEY"),service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY"),paystack=Deno.env.get("PAYSTACK_SECRET_KEY");
 if(!token||!url||!anon||!service)return reply({error:"Sign in required or payout service unavailable"},401,origin);
 if(!paystack)return reply({error:"Paystack transfer service is not configured. No transfer was initiated."},503,origin);
 if(!/^sk_(test|live)_/.test(paystack))return reply({error:"Paystack transfer key configuration is invalid. No transfer was initiated."},503,origin);
 if(paystack.startsWith("sk_live_")&&(Deno.env.get("PAYSTACK_ALLOW_LIVE_PAYMENTS")!=="true"||Deno.env.get("PAYSTACK_ALLOW_LIVE_PAYOUTS")!=="true"))return reply({error:"Live driver payouts are locked until explicit launch approval. No transfer was initiated."},503,origin);
 const user=createClient(url,anon,{global:{headers:{Authorization:`Bearer ${token}`}},auth:{persistSession:false,autoRefreshToken:false}});
 const {data:authData,error:authError}=await user.auth.getUser(token);if(authError||!authData.user)return reply({error:"Session could not be verified"},401,origin);
 const {data:sessionOk,error:sessionError}=await user.rpc("timovo_validate_active_session");if(sessionError||sessionOk!==true)return reply({error:"Sign in again on this device"},401,origin);
 const admin=createClient(url,service,{auth:{persistSession:false,autoRefreshToken:false}});
 const {data:transfer,error:transferError}=await admin.from("driver_payout_transfers").select("id,reference,amount_kobo,currency,status,purpose,compensation_id,driver_id,booking_id,payment_attempt_id,fare_quote_id,gross_fare,platform_fee,driver_net,commission_rate").eq("id",transferId).maybeSingle();
 if(transferError||!transfer||transfer.status!=="prepared")return reply({error:"Transfer is not prepared or has already been claimed"},409,origin);
 const {data:recipient,error:recipientError}=await admin.from("driver_payout_recipients").select("recipient_code,status,currency").eq("driver_id",transfer.driver_id).eq("provider","paystack").maybeSingle();
 if(recipientError||!recipient||recipient.status!=="active"||recipient.currency!=="NGN")return reply({error:"An active NGN Paystack payout recipient is required"},409,origin);
 if(transfer.purpose==="cancellation_compensation"){
  if(!transfer.compensation_id)return reply({error:"Compensation transfer record is incomplete"},409,origin);
  const {data:comp,error:compError}=await admin.from("driver_cancellation_compensations").select("id,decision_status,amount,driver_id").eq("id",transfer.compensation_id).maybeSingle();
  if(compError||!comp||comp.decision_status!=="approved"||comp.driver_id!==transfer.driver_id||Math.round(Number(comp.amount)*100)!==Number(transfer.amount_kobo))return reply({error:"Approved compensation amount and driver must match before transfer"},409,origin);
 }else if(transfer.purpose==="trip_earnings"){
  if(!transfer.booking_id||!transfer.payment_attempt_id||!transfer.fare_quote_id||Math.round(Number(transfer.driver_net)*100)!==Number(transfer.amount_kobo)||Math.round(Number(transfer.gross_fare)*100)!==Math.round(Number(transfer.platform_fee)*100)+Math.round(Number(transfer.driver_net)*100)||Number(transfer.commission_rate)<0||Number(transfer.commission_rate)>0.25)return reply({error:"Trip earnings payout snapshot is incomplete or inconsistent"},409,origin);
  const {data:booking,error:bookingError}=await admin.from("bookings").select("id,status,driver_id,agreed_fare,currency,customer_id").eq("id",transfer.booking_id).maybeSingle();
  const {data:payment,error:paymentError}=await admin.from("trip_payment_attempts").select("id,booking_id,payer_id,provider,amount,currency,status,amount_refunded,paid_at,provider_reference").eq("id",transfer.payment_attempt_id).maybeSingle();
  if(bookingError||!booking||booking.status!=="completed"||booking.driver_id!==transfer.driver_id||Number(booking.agreed_fare)!==Number(transfer.gross_fare)||booking.currency!=="NGN"||paymentError||!payment||payment.booking_id!==booking.id||payment.payer_id!==booking.customer_id||payment.provider!=="paystack"||payment.currency!=="NGN"||payment.status!=="succeeded"||Number(payment.amount)!==Number(transfer.gross_fare)||Number(payment.amount_refunded)!==0||!payment.paid_at||!payment.provider_reference)return reply({error:"Completed trip and fully paid, non-refunded passenger payment must still match before transfer"},409,origin);
 }else return reply({error:"Unsupported driver transfer purpose"},409,origin);
 const {data:claim,error:claimError}=await user.rpc("admin_claim_driver_payout_transfer",{p_transfer_id:transferId});
 if(claimError||!claim?.length)return reply({error:claimError?.message??"Transfer could not be claimed"},403,origin);
 const item=claim[0];
 const {data:claimed,error:claimedError}=await admin.from("driver_payout_transfers").select("status,reference,amount_kobo,recipient_code_snapshot").eq("id",transferId).maybeSingle();
 if(claimedError||!claimed||claimed.status!=="initiating"||claimed.reference!==item.transfer_reference||Number(claimed.amount_kobo)!==Number(item.amount_kobo)||!claimed.recipient_code_snapshot)return reply({error:"Transfer claim or recipient snapshot could not be verified"},409,origin);
 const payoutRecipientCode=claimed.recipient_code_snapshot;
 const transferResponse=await fetch("https://api.paystack.co/transfer",{method:"POST",headers:{Authorization:`Bearer ${paystack}`,"Content-Type":"application/json"},body:JSON.stringify({source:"balance",amount:Number(transfer.amount_kobo),recipient:payoutRecipientCode,reference:transfer.reference,currency:"NGN",reason:transfer.purpose==="trip_earnings"?"TIMOVO verified driver trip earnings":"TIMOVO approved driver cancellation compensation"}),signal:AbortSignal.timeout(12000)}).catch(()=>null);
 if(!transferResponse)return reply({status:"initiating",message:"Paystack response timed out. This reference is locked against duplicate initiation; reconcile it in Paystack before retrying."},202,origin);
 const provider=await transferResponse.json().catch(()=>({}));
 if(!transferResponse.ok||provider.status!==true||provider.data?.reference!==transfer.reference||Number(provider.data?.amount)!==Number(transfer.amount_kobo)||provider.data?.currency!=="NGN"){
  // The provider response did not prove whether a transfer was created.
  // Keep the claimed reference locked for manual reconciliation; do not send
  // an unsupported status to the verified-event RPC or risk a duplicate retry.
  return reply({status:"initiating",error:"Paystack did not return a verifiable matching transfer response. This reference remains locked for manual reconciliation; no paid status was recorded.",providerMessage:String(provider.message??"Transfer response could not be verified")},202,origin);
 }
 const verifyResponse=await fetch(`https://api.paystack.co/transfer/verify/${encodeURIComponent(transfer.reference)}`,{headers:{Authorization:`Bearer ${paystack}`},signal:AbortSignal.timeout(10000)}).catch(()=>null);
 if(!verifyResponse)return reply({status:"initiating",message:"Paystack accepted the transfer but verification timed out. The reference is locked; reconcile it in Paystack before retrying."},202,origin);
 const verified=await verifyResponse.json().catch(()=>({}));const tx=verified.data;
 const expectedDomain=paystack.startsWith("sk_live_")?"live":"test";
 if(!verifyResponse.ok||verified.status!==true||tx?.reference!==transfer.reference||Number(tx?.amount)!==Number(transfer.amount_kobo)||tx?.currency!=="NGN"||tx?.recipient?.recipient_code!==payoutRecipientCode||(tx?.domain&&tx.domain!==expectedDomain))
  return reply({status:"initiating",message:"Paystack verification did not match the submitted transfer. The reference is locked for manual reconciliation; no paid status was recorded."},202,origin);
 const providerStatus=String(tx?.status??"").toLowerCase();
 if(!["pending","otp","success","failed","reversed"].includes(providerStatus))return reply({status:"initiating",message:"Paystack returned a status requiring manual reconciliation. No paid status was recorded."},202,origin);
 const {error:recordError}=await admin.rpc("record_paystack_driver_transfer_event",{p_reference:transfer.reference,p_status:providerStatus,p_transfer_code:String(tx?.transfer_code??provider.data?.transfer_code??""),p_verified_at:["success","failed","reversed"].includes(providerStatus)?new Date().toISOString():null,p_failure_reason:providerStatus==="failed"?String(tx?.failures?.message??"Transfer failed"):null});
 if(recordError)return reply({status:"initiating",message:"Paystack verification succeeded but TIMOVO could not reconcile the response. The same reference is locked; check Paystack before any retry."},202,origin);
 const {data:storedState,error:storedStateError}=await admin.from("driver_payout_transfers").select("status").eq("reference",transfer.reference).maybeSingle();
 if(storedStateError||!storedState)return reply({status:"initiating",message:"Paystack was verified but TIMOVO could not confirm the saved state. Keep this reference locked for manual review."},202,origin);
 if(storedState.status!==providerStatus)return reply({status:storedState.status,providerStatus,reconciliationRequired:true,message:"Paystack's verified status conflicts with TIMOVO's protected transfer state. Manual review is required; do not initiate another transfer."},409,origin);
 return reply({status:providerStatus,reference:transfer.reference,amountKobo:transfer.amount_kobo,message:providerStatus==="success"?"Paystack verified the transfer as successful.":providerStatus==="otp"?"Paystack requires administrator OTP approval.":providerStatus==="pending"?"Transfer initiated and awaiting final Paystack confirmation.":"Paystack reports "+providerStatus+"; no paid status was recorded."},200,origin);
});