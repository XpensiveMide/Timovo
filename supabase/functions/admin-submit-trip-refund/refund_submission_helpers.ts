export type RefundClaim = {
 action:"submit"|"reconcile"; request_id:string; payment_reference:string;
 amount_kobo:number; currency:string; refund_reference:string; request_status:"approved"|"processing"|"needs_attention"|"processed";
};
export function validateRefundMatch(refund:any,transactionId:number,claim:RefundClaim) {
 const tx=typeof refund?.transaction==="object"?refund.transaction?.id:refund?.transaction;
 return String(refund?.reference??"")===claim.refund_reference
  && String(tx)===String(transactionId) && refund?.currency===claim.currency
  && Number(refund?.amount)===claim.amount_kobo && Number.isSafeInteger(Number(refund?.id))
  && ["pending","processing","processed","failed","needs_attention","needs-attention"].includes(String(refund?.status??"").toLowerCase());
}
export async function findExistingRefund(fetcher:typeof fetch,secret:string,claim:RefundClaim) {
 const u=new URL("https://api.paystack.co/refund");u.searchParams.set("reference",claim.refund_reference);
 const response=await fetcher(u,{headers:{Authorization:`Bearer ${secret}`}}).catch(()=>null);
 if(!response?.ok)return null;
 const result=await response.json().catch(()=>({}));
 const rows=Array.isArray(result?.data)?result.data:result?.data&&typeof result.data==="object"?[result.data]:[];
 const matches=rows.filter((r:any)=>String(r?.reference??"")===claim.refund_reference);
 if(!result?.status||matches.length!==1)return null;
 const txResponse=await fetcher(`https://api.paystack.co/transaction/verify/${encodeURIComponent(claim.payment_reference)}`,
  {headers:{Authorization:`Bearer ${secret}`}}).catch(()=>null);
 if(!txResponse?.ok)return null;
 const txResult=await txResponse.json().catch(()=>({})),tx=txResult?.data;
 if(!txResult?.status||tx?.reference!==claim.payment_reference||tx?.currency!==claim.currency
  ||!Number.isSafeInteger(Number(tx?.id))||!Number.isSafeInteger(Number(tx?.amount))
  ||Number(tx.amount)<claim.amount_kobo||!["success","reversed"].includes(String(tx?.status??"").toLowerCase()))return null;
 return validateRefundMatch(matches[0],Number(tx.id),claim)?matches[0]:null;
}
