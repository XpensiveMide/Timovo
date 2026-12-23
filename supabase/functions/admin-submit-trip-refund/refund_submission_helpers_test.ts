import {fetchAuthoritativeProcessedRefundTotal,findExistingRefund,validateRefundMatch} from "./refund_submission_helpers.ts";
const mode="test" as const;
const claim={action:"reconcile" as const,request_id:"11111111-1111-4111-8111-111111111111",
 payment_reference:"TIMOVO-PAYMENT-1",amount_kobo:25000,currency:"NGN",
 refund_reference:"TIMOVO_REFUND_11111111111141118111111111111111",request_status:"processing" as const};
Deno.test("matches exact refund identity, transaction, amount and currency",()=>{
 const row={id:91,reference:claim.refund_reference,transaction:77,amount:25000,currency:"NGN",status:"pending"};
 if(!validateRefundMatch(row,77,claim))throw Error("Exact match rejected");
 for(const bad of [{...row,amount:25001},{...row,transaction:78},{...row,reference:"other"},{...row,currency:"USD"}])
  if(validateRefundMatch(bad,77,claim))throw Error("Mismatched refund accepted");
});
Deno.test("reconciles an exact provider refund without creating one",async()=>{
 const fake:typeof fetch=async(input)=>{
  const u=String(input);
  if(u.includes("/refund?"))return Response.json({status:true,data:[{id:91,reference:claim.refund_reference,transaction:77,amount:25000,currency:"NGN",status:"processing"}]});
  if(u.includes("/transaction/verify/"))return Response.json({status:true,data:{id:77,reference:claim.payment_reference,amount:100000,currency:"NGN",status:"success",domain:"test"}});
  throw Error("Unexpected request");
 };
 const row=await findExistingRefund(fake,"test-secret",claim,mode);
 if(!row||row.id!==91)throw Error("Exact existing refund not recovered");
});
Deno.test("missing, ambiguous, mismatched and unavailable refunds fail closed",async()=>{
 const missing:typeof fetch=async()=>Response.json({status:true,data:[]});
 const ambiguous:typeof fetch=async()=>Response.json({status:true,data:[
  {id:91,reference:claim.refund_reference},{id:92,reference:claim.refund_reference}]});
 const mismatch:typeof fetch=async(input)=>String(input).includes("/refund?")
  ?Response.json({status:true,data:[{id:91,reference:claim.refund_reference,transaction:77,amount:25001,currency:"NGN"}]})
  :Response.json({status:true,data:{id:77,reference:claim.payment_reference,currency:"NGN"}});
 const unavailable:typeof fetch=async()=>new Response("down",{status:503});
 for(const fn of [missing,ambiguous,mismatch,unavailable])
  if(await findExistingRefund(fn,"test-secret",claim,mode))throw Error("Unsafe provider result accepted");
});

Deno.test("authoritative refund total requires two identical scans and uses observation time",async()=>{
 let refundCalls=0;
 const fake:typeof fetch=async(input)=>{
  const u=String(input);
  if(u.includes("/transaction/verify/"))return Response.json({status:true,data:{id:77,reference:claim.payment_reference,amount:100000,currency:"NGN",status:"success",domain:"test"}});
  refundCalls++;
  return Response.json({status:true,data:[{id:91,transaction:77,amount:25000,currency:"NGN",status:"processed",updatedAt:"2026-01-01T10:00:00Z"}]});
 };
 const result=await fetchAuthoritativeProcessedRefundTotal(fake,"test-secret",claim.payment_reference,"NGN",100000,mode,"2026-12-21T10:00:00.000Z");
 if(result.processedRefundKobo!==25000||result.observedAt!=="2026-12-21T10:00:00.000Z"||refundCalls!==2)
  throw Error("Stable observation did not return the expected aggregate");
});
Deno.test("authoritative refund total rejects changing paginated history",async()=>{
 let refundCalls=0;
 const fake:typeof fetch=async(input)=>{
  const u=String(input);
  if(u.includes("/transaction/verify/"))return Response.json({status:true,data:{id:77,reference:claim.payment_reference,amount:100000,currency:"NGN",status:"success",domain:"test"}});
  refundCalls++;
  return Response.json({status:true,data:[{id:91,transaction:77,amount:refundCalls===1?25000:30000,currency:"NGN",status:"processed",updatedAt:"2026-01-01T10:00:00Z"}]});
 };
 let rejected=false;
 try{await fetchAuthoritativeProcessedRefundTotal(fake,"test-secret",claim.payment_reference,"NGN",100000,mode)}catch{rejected=true}
 if(!rejected||refundCalls!==2)throw Error("Changing refund history must fail closed");
});

Deno.test("existing refund recovery rejects missing or mismatched Paystack domain",async()=>{
 for(const domain of [undefined,"live"]){
  const fake:typeof fetch=async(input)=>{
   if(String(input).includes("/refund?"))return Response.json({status:true,data:[{id:91,reference:claim.refund_reference,transaction:77,amount:25000,currency:"NGN",status:"processing"}]});
   return Response.json({status:true,data:{id:77,reference:claim.payment_reference,amount:100000,currency:"NGN",status:"success",...(domain?{domain}:{})}});
  };
  if(await findExistingRefund(fake,"test-secret",claim,mode))throw Error("Wrong Paystack domain accepted");
 }
});
Deno.test("authoritative totals reject missing or mismatched Paystack domain",async()=>{
 for(const domain of [undefined,"live"]){
  const fake:typeof fetch=async(input)=>{
   if(String(input).includes("/transaction/verify/"))return Response.json({status:true,data:{id:77,reference:claim.payment_reference,amount:100000,currency:"NGN",status:"success",...(domain?{domain}:{})}});
   return Response.json({status:true,data:[]});
  };
  let rejected=false;
  try{await fetchAuthoritativeProcessedRefundTotal(fake,"test-secret",claim.payment_reference,"NGN",100000,mode)}catch{rejected=true}
  if(!rejected)throw Error("Wrong Paystack domain accepted in authoritative totals");
 }
});
