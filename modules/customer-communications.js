/* Phase H — manual WhatsApp helper and owner-controlled customer portal provisioning. */
(function(){
'use strict';
const $=id=>document.getElementById(id),safe=window.RahiServices.escapeHtml;
const templates={
 booking:'Assalam-o-Alaikum {name}, your booking update from RAHI ELITE Travel Agency: {details}. For assistance, please contact our office.',
 documents:'Assalam-o-Alaikum {name}, this is a reminder from RAHI ELITE Travel Agency regarding your pending travel documents. Please contact us if you need assistance.',
 visa:'Assalam-o-Alaikum {name}, your visa application update from RAHI ELITE Travel Agency is: {details}. We will share further updates when available.',
 followup:'Assalam-o-Alaikum {name}, we are following up on your travel enquiry with RAHI ELITE Travel Agency. Please let us know if you would like any assistance.',
 payment:'Assalam-o-Alaikum {name}, this is a friendly reminder from RAHI ELITE Travel Agency to review your outstanding invoice with our office. Please contact us for the latest statement.'
};
function customer(){return (window.customers||[]).find(c=>c.id===$('waCustomer')?.value);}
function renderWhatsAppHelper(){
 const s=$('waCustomer');if(!s)return;const selected=s.value;
 s.innerHTML='<option value="">Select customer</option>'+(window.customers||[]).map(c=>'<option value="'+safe(c.id)+'">'+safe(c.name)+' · '+safe(c.phone||'No phone')+'</option>').join('');
 if(selected)s.value=selected;
 updateWhatsAppTemplate();
}
function updateWhatsAppTemplate(){
 const c=customer(),key=$('waTemplate')?.value||'followup',template=templates[key]||templates.followup;
 if($('waPhone')&&c&&!$('waPhone').value)$('waPhone').value=c.phone||'';
 if($('waMessage'))$('waMessage').value=template.replaceAll('{name}',c?.name||'Customer').replaceAll('{details}',$('waDetails')?.value.trim()||'[add a verified update]');
}
function openWhatsAppChat(){
 const phone=String($('waPhone')?.value||'').replace(/[^0-9]/g,'');
 const normalized=phone.startsWith('00')?phone.slice(2):phone.startsWith('0')?'92'+phone.slice(1):phone;
 const msg=$('waMessage')?.value.trim()||'';
 if(normalized.length<10||normalized.length>15)return message('Enter a valid WhatsApp number with country code.',true);
 if(!msg)return message('Enter a message before opening WhatsApp.',true);
 window.open('https://wa.me/'+normalized+'?text='+encodeURIComponent(msg),'_blank','noopener,noreferrer');
}
async function loadPortalAccess(){
 const host=$('portalAccessBody');if(!host||!activeBranchId)return;
 if(!v11ClientCan('customers','view')){host.innerHTML='<tr><td colspan="4">Customer view permission required.</td></tr>';return;}
 const {data,error}=await db.from('customer_portal_access').select('id,customer_id,auth_user_id,is_active,created_at').eq('branch_id',activeBranchId).order('created_at',{ascending:false});
 if(error){host.innerHTML='<tr><td colspan="4">Portal access table is not available until the Phase H migration is deployed.</td></tr>';return;}
 const rows=data||[];
 host.innerHTML=rows.map(a=>{const c=customers.find(x=>x.id===a.customer_id);return '<tr><td>'+safe(c?.name||'Customer')+'</td><td><code>'+safe(a.auth_user_id)+'</code></td><td><span class="pill">'+(a.is_active?'Active':'Disabled')+'</span></td><td>'+(a.is_active&&v11ClientCan('customers','edit')?'<button class="danger" onclick="disableCustomerPortal(\''+safe(a.id)+'\')">Disable</button>':'—')+'</td></tr>';}).join('')||'<tr><td colspan="4">No customer portal accounts provisioned.</td></tr>';
}
async function enableCustomerPortal(){
 if(!navigator.onLine)return message('Portal access must be provisioned online.',true);
 if(!v11ClientCan('customers','edit'))return message('Customer edit permission is required to provision portal access.',true);
 const customerId=$('portalCustomer')?.value,uid=$('portalUserId')?.value.trim();
 if(!customerId||! /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(uid||''))return message('Select a customer and enter the customer Auth User UUID.',true);
 const {error}=await db.from('customer_portal_access').insert({branch_id:activeBranchId,customer_id:customerId,auth_user_id:uid,created_by:v11User.id,is_active:true});
 if(error)return message('Portal access was not enabled: '+error.message,true);
 $('portalUserId').value='';await loadPortalAccess();message('Customer portal access enabled for the selected account.');
}
async function disableCustomerPortal(id){
 if(!navigator.onLine)return message('Portal access must be disabled online.',true);
 if(!v11ClientCan('customers','edit')||!confirm('Disable this customer portal account? Existing customer records will remain unchanged.'))return;
 const {error}=await db.from('customer_portal_access').update({is_active:false,updated_at:new Date().toISOString()}).eq('id',id).eq('branch_id',activeBranchId);
 if(error)return message('Portal access could not be disabled: '+error.message,true);
 await loadPortalAccess();message('Customer portal access disabled. No customer records were deleted.');
}
window.renderWhatsAppHelper=renderWhatsAppHelper;
window.updateWhatsAppTemplate=updateWhatsAppTemplate;
window.openWhatsAppChat=openWhatsAppChat;
window.loadPortalAccess=loadPortalAccess;
window.enableCustomerPortal=enableCustomerPortal;
window.disableCustomerPortal=disableCustomerPortal;
})();
