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
  if(new TextEncoder().encode(raw).byteLength>1024)return reply({error:"Request too large"},413,origin);
  let body:Record<string,unknown>;
  try{const parsed=JSON.parse(raw);if(!parsed||typeof parsed!=="object"||Array.isArray(parsed))throw new Error();body=parsed;}catch{return reply({error:"Invalid request"},400,origin);}
  const transferId=String(body.transferId??"");
  const otp=String(body.otp??"").trim();
  if(!validUuid(transferId)||!/^\d{6}$/.test(otp))return reply({error:"A valid transfer ID and six-digit OTP are required"},400,origin);

  const token=(req.headers.get("Authorization")??"").match(/^Bearer\s+(.+)$/i)?.[1];
  const url=Deno.env.get("SUPABASE_URL"),anon=Deno.env.get("SUPABASE_ANON_KEY"),service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY"),paystack=Deno.env.get("PAYSTACK_SECRET_KEY");
  if(!token||!url||!anon||!service)return reply({error:"Sign in required or payout service unavailable"},401,origin);
  const keyMode=getPaystackKeyMode(paystack);
  if(keyMode!=="test")return reply({error:"OTP payout finalization is restricted to Paystack test mode until independently approved."},503,origin);

  const user=createClient(url,anon,{global:{headers:{Authorization:`Bearer ${token}`}},auth:{persistSession:false,autoRefreshToken:false}});
  const {data:authData,error:authError}=await user.auth.getUser(token);
  if(authError||!authData.user)return reply({error:"Session could not be verified"},401,origin);
  const {data:sessionOk,error:sessionError}=await user.rpc("timovo_validate_active_session");
  if(sessionError||sessionOk!==true)return reply({error:"Sign in again on this device"},401,origin);
  const {data:queue,error:queueError}=await user.rpc("admin_list_driver_payout_transfers",{p_limit:200});
  if(queueError||!Array.isArray(queue))return reply({error:"Administrator MFA is required"},403,origin);
  const row=queue.find((item:Record<string,unknown>)=>item.id===transferId);
  if(!row||row.status!=="otp")return reply({error:"This transfer is not awaiting OTP approval"},409,origin);

  const admin=createClient(url,service,{auth:{persistSession:false,autoRefreshToken:false}});
  const {data:transfer,error:transferError}=await admin.from("driver_payout_transfers")
    .select("id,reference,amount_kobo,currency,status,purpose,compensation_id,driver_id,booking_id,payment_attempt_id,fare_quote_id,gross_fare,platform_fee,driver_net,commission_rate,provider_transfer_code")
    .eq("id",transferId).maybeSingle();
  if(transferError||!transfer||transfer.status!=="otp"||typeof transfer.provider_transfer_code!=="string"||!transfer.provider_transfer_code.trim())
    return reply({error:"The authoritative transfer is not awaiting OTP approval"},409,origin);
  const amountKobo=Number(transfer.amount_kobo);
  if(!Number.isSafeInteger(amountKobo)||amountKobo<=0||transfer.currency!=="NGN"||typeof transfer.reference!=="string"||!transfer.reference.trim())
    return reply({error:"Transfer snapshot is incomplete"},409,origin);

  if(transfer.purpose==="cancellation_compensation"){
    if(!transfer.compensation_id)return reply({error:"Compensation transfer record is incomplete"},409,origin);
    const {data:comp,error:compError}=await admin.from("driver_cancellation_compensations")
      .select("id,decision_status,amount,currency,driver_id").eq("id",transfer.compensation_id).maybeSingle();
    if(compError||!comp||comp.decision_status!=="approved"||comp.currency!=="NGN"||comp.driver_id!==transfer.driver_id||Math.round(Number(comp.amount)*100)!==amountKobo)
      return reply({error:"Approved compensation amount and driver must still match before OTP finalization"},409,origin);
  }else if(transfer.purpose==="trip_earnings"){
    const grossKobo=Math.round(Number(transfer.gross_fare)*100);
    const feeKobo=Math.round(Number(transfer.platform_fee)*100);
    const netKobo=Math.round(Number(transfer.driver_net)*100);
    if(!transfer.booking_id||!transfer.payment_attempt_id||!transfer.fare_quote_id||
      !Number.isSafeInteger(grossKobo)||!Number.isSafeInteger(feeKobo)||!Number.isSafeInteger(netKobo)||
      grossKobo<=0||feeKobo<0||netKobo<=0||grossKobo!==feeKobo+netKobo||
      netKobo!==amountKobo||
      !Number.isFinite(Number(transfer.commission_rate))||Number(transfer.commission_rate)<0||Number(transfer.commission_rate)>0.25)
      return reply({error:"Trip-earnings payout snapshot is incomplete or inconsistent"},409,origin);
    const {data:booking,error:bookingError}=await admin.from("bookings")
      .select("id,status,driver_id,agreed_fare,currency,customer_id").eq("id",transfer.booking_id).maybeSingle();
    const {data:payment,error:paymentError}=await admin.from("trip_payment_attempts")
      .select("id,booking_id,payer_id,provider,amount,currency,status,amount_refunded,paid_at,provider_reference")
      .eq("id",transfer.payment_attempt_id).maybeSingle();
    if(bookingError||!booking||booking.status!=="completed"||booking.driver_id!==transfer.driver_id||
      Math.round(Number(booking.agreed_fare)*100)!==grossKobo||booking.currency!=="NGN"||
      paymentError||!payment||payment.booking_id!==booking.id||payment.payer_id!==booking.customer_id||
      payment.provider!=="paystack"||payment.currency!=="NGN"||payment.status!=="succeeded"||
      Math.round(Number(payment.amount)*100)!==grossKobo||Number(payment.amount_refunded)!==0||
      !payment.paid_at||typeof payment.provider_reference!=="string"||!payment.provider_reference.trim())
      return reply({error:"Completed trip and fully paid, non-refunded passenger payment must still match before OTP finalization"},409,origin);
  }else return reply({error:"Unsupported driver transfer purpose"},409,origin);

  const {data:recipient,error:recipientError}=await admin.from("driver_payout_recipients")
    .select("recipient_code,status,currency").eq("driver_id",transfer.driver_id).eq("provider","paystack").maybeSingle();
  if(recipientError||!recipient||recipient.status!=="active"||recipient.currency!=="NGN"||
    typeof recipient.recipient_code!=="string"||!recipient.recipient_code.trim())
    return reply({error:"Verified NGN Paystack payout recipient is unavailable"},409,origin);

  const {data:claimed,error:claimError}=await admin.rpc("claim_driver_payout_otp_finalization",{p_reference:transfer.reference});
  if(claimError||claimed!==true)return reply({error:"This OTP transfer is already being finalized or requires manual reconciliation"},409,origin);

  const {data:claimed,error:claimError}=await admin.rpc("claim_driver_payout_otp_finalization",{p_reference:transfer.reference});
  if(claimError||claimed!==true)return reply({error:"This OTP finalization has already been claimed or requires manual reconciliation."},409,origin);

  const finalize=await fetch("https://api.paystack.co/transfer/finalize_transfer",{
    method:"POST",headers:{Authorization:`Bearer ${paystack}`,"Content-Type":"application/json"},
    body:JSON.stringify({transfer_code:transfer.provider_transfer_code,otp}),signal:AbortSignal.timeout(12000),
  }).catch(()=>null);
  const finalized=finalize?await finalize.json().catch(()=>({})):({status:false});

  // Verify even after a timeout or provider rejection. Only a verified OTP state may be released for another attempt.
  const verify=await fetch(`https://api.paystack.co/transfer/verify/${encodeURIComponent(transfer.reference)}`,{
    headers:{Authorization:`Bearer ${paystack}`},signal:AbortSignal.timeout(10000),
  }).catch(()=>null);
  if(!verify)return reply({status:"initiating",message:"Paystack verification timed out. This transfer remains locked against duplicate OTP finalization."},202,origin);
  const verified=await verify.json().catch(()=>({}));
  if(!verify.ok||!matchesPaystackTransferIdentity(verified,{
    reference:transfer.reference,amountKobo,recipientCode:recipient.recipient_code,transferCode:transfer.provider_transfer_code,keyMode,
  }))return reply({status:"initiating",message:"Paystack verification did not match the expected transfer. The OTP claim remains locked for manual reconciliation."},202,origin);

  const tx=verified.data as Record<string,unknown>;
  const status=String(tx.status??"").toLowerCase();
  if(!["pending","otp","success","failed","reversed"].includes(status))return reply({status:"initiating",message:"Transfer remains locked for manual reconciliation."},202,origin);
  const {error:recordError}=await admin.rpc("record_paystack_driver_transfer_event",{
    p_reference:transfer.reference,p_status:status,p_transfer_code:transfer.provider_transfer_code,
    p_verified_at:["success","failed","reversed"].includes(status)?new Date().toISOString():null,
    p_failure_reason:status==="failed"?String((tx.failures as Record<string,unknown>|undefined)?.message??"Transfer failed").slice(0,500):null,
  });
  if(recordError)return reply({status:"initiating",message:"Provider verification succeeded but reconciliation failed. The claim remains locked for manual reconciliation."},202,origin);
  if(!finalize||!finalize.ok||finalized.status!==true){
    if(status==="otp")return reply({status:"otp",message:"Paystack confirms the transfer is still awaiting OTP. The claim was safely released; check the code and retry."},422,origin);
  }
  return reply({status,reference:transfer.reference,message:status==="success"?"Paystack verified successful payout.":status==="pending"?"OTP approved; transfer is processing.":status==="otp"?"Transfer remains awaiting OTP approval.":"Paystack reports "+status+"."},200,origin);
});
