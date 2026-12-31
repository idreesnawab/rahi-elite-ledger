/* RAHI ELITE V11 — Agent / Company / Bank / Passenger profiles and ledgers */
(function(){
 'use strict';
 let parties=[],entries=[],selected=null,filter='all';
 const $=id=>document.getElementById(id), esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
 const money=n=>Number(n||0).toLocaleString('en-PK',{maximumFractionDigits:2});
 const today=()=>new Date().toISOString().slice(0,10);
 function msg(s,bad=false){const e=$('agencyMsg');if(e){e.textContent=s;e.className=bad?'msg err':'msg';}}
 function can(action,type){return typeof v11ClientCan==='function'&&v11ClientCan(type==='passenger'?'customers':'suppliers',action);}
 function partyTypeLabel(t){return ({agent:'Agent',company:'Company',bank:'Bank',passenger:'Passenger'})[t]||t;}
 async function load(){
  if(!window.navigator.onLine && window.RahiOfflineDB?.getAll){try{parties=(await window.RahiOfflineDB.all('agency_parties')||[]).filter(x=>x.branch_id===activeBranchId);entries=(await window.RahiOfflineDB.all('agency_party_ledger')||[]).filter(x=>x.branch_id===activeBranchId);}catch(_){parties=[];entries=[];}}
  else {
   const [p,l]=await Promise.all([db.from('agency_parties').select('*').eq('branch_id',activeBranchId).order('name'),db.from('agency_party_ledger').select('*').eq('branch_id',activeBranchId).order('entry_date',{ascending:false})]);
   if(p.error||l.error){msg('Agency profiles are not ready: '+(p.error||l.error).message,true);return;}
   parties=p.data||[];entries=l.data||[];
  }
  render();
 }
 function render(){
  const host=$('agencyPartiesBody');if(!host)return;
  const q=($('agencySearch')?.value||'').trim().toLowerCase();
  const rows=parties.filter(p=>(filter==='all'||p.party_type===filter)&&p.is_active!==false&&[p.name,p.agency_name,p.phone,p.mobile,p.email,p.passport].some(x=>String(x||'').toLowerCase().includes(q)));
  host.innerHTML=rows.map(p=>{const bal=balance(p);return '<tr><td><b>'+esc(p.name)+'</b><small class="muted">'+esc(p.agency_name||partyTypeLabel(p.party_type))+'</small></td><td>'+esc(partyTypeLabel(p.party_type))+'</td><td>'+esc(p.mobile||p.phone||'—')+'</td><td>'+esc(p.currency)+' '+money(Math.abs(bal))+' '+(bal>0?'Dr':bal<0?'Cr':'')+'</td><td><div class="actions"><button class="light" onclick="agencyOpen(\''+p.id+'\')">Open</button><button class="light" onclick="agencyEdit(\''+p.id+'\')">Edit</button></div></td></tr>';}).join('')||'<tr><td colspan="5">No profiles found.</td></tr>';
 }
 function balance(p){const opening=(p.opening_side==='credit'?-1:1)*Number(p.opening_balance||0);return opening+entries.filter(x=>x.party_id===p.id&&(x.currency||'PKR')===p.currency).reduce((n,x)=>n+Number(x.debit||0)-Number(x.credit||0),0);}
 function form(p){
  $('agencyForm').classList.remove('hidden');$('agencyId').value=p?.id||'';
  ['Name','AgencyName','Mobile','Phone','Email','Address','Passport','Cnic','Opening','Notes'].forEach(k=>{const id='ap'+k,e=$(id);if(e)e.value=p?.[({Name:'name',AgencyName:'agency_name',Mobile:'mobile',Phone:'phone',Email:'email',Address:'address',Passport:'passport',Cnic:'cnic',Opening:'opening_balance',Notes:'notes'})[k]]??'';});
  $('apType').value=p?.party_type||filter!=='all'&&filter||'agent';$('apCurrency').value=p?.currency||'PKR';$('apSide').value=p?.opening_side||'debit';$('agencyFormTitle').textContent=p?'Edit Profile':'Add Profile';
 }
 window.agencyNew=()=>form(null);
 window.agencyEdit=id=>form(parties.find(p=>p.id===id));
 window.agencyCancel=()=>{$('agencyForm').classList.add('hidden');};
 window.agencySave=async()=>{
  const id=$('agencyId').value,type=$('apType').value,name=$('apName').value.trim(),opening=Number($('apOpening').value||0);
  if(!name)return msg('Name is required.',true);if(!Number.isFinite(opening)||opening<0)return msg('Opening balance must be zero or more.',true);
  if(!can(id?'edit':'add',type))return msg('You do not have permission for this profile.',true);
  const data={branch_id:activeBranchId,party_type:type,name,agency_name:$('apAgencyName').value.trim(),mobile:$('apMobile').value.trim(),phone:$('apPhone').value.trim(),email:$('apEmail').value.trim(),address:$('apAddress').value.trim(),passport:$('apPassport').value.trim(),cnic:$('apCnic').value.trim(),opening_balance:opening,opening_side:$('apSide').value,currency:$('apCurrency').value,notes:$('apNotes').value.trim()};
  const res=id?await db.from('agency_parties').update(data).eq('id',id).eq('branch_id',activeBranchId).select().single():await db.from('agency_parties').insert(data).select().single();
  if(res.error)return msg(res.error.message,true);$('agencyForm').classList.add('hidden');await load();msg('Profile saved successfully.');
 };
 window.agencyFilter=v=>{filter=v;render();};
 window.agencyOpen=async id=>{
  selected=parties.find(p=>p.id===id);if(!selected)return;
  const rows=entries.filter(x=>x.party_id===id&&(x.currency||'PKR')===selected.currency).sort((a,b)=>a.entry_date.localeCompare(b.entry_date)||String(a.created_at).localeCompare(String(b.created_at)));
  let run=(selected.opening_side==='credit'?-1:1)*Number(selected.opening_balance||0);
  const body=rows.map(x=>{run+=Number(x.debit||0)-Number(x.credit||0);return '<tr><td>'+esc(x.entry_date)+'</td><td>'+esc(x.entry_no)+'</td><td>'+esc(x.details)+'</td><td>'+money(x.debit)+'</td><td>'+money(x.credit)+'</td><td>'+money(Math.abs(run))+' '+(run>0?'Dr':run<0?'Cr':'')+'</td></tr>';}).join('');
  $('agencyStatement').innerHTML='<div class="topline"><div><h3>'+esc(selected.name)+' — '+partyTypeLabel(selected.party_type)+'</h3><p>'+esc(selected.agency_name||'')+' '+esc(selected.mobile||selected.phone||'')+'</p></div><div class="actions"><button class="light" onclick="agencyPrint()">Print / PDF</button><button class="light" onclick="agencyHideStatement()">Close</button></div></div><div class="tablewrap"><table><thead><tr><th>Date</th><th>Number</th><th>Details</th><th>Debit</th><th>Credit</th><th>Net Balance</th></tr></thead><tbody><tr><td colspan="5">Opening Balance ('+esc(selected.opening_side)+')</td><td>'+esc(selected.currency)+' '+money(selected.opening_balance)+'</td></tr>'+body+'</tbody></table></div><div class="stat"><small>Current Balance</small><strong>'+esc(selected.currency)+' '+money(Math.abs(balance(selected)))+' '+(balance(selected)>0?'Dr':balance(selected)<0?'Cr':'')+'</strong></div><div class="formbox"><h4>Add Ledger Entry</h4><div class="row"><div><label>Date</label><input id="aleDate" type="date" value="'+today()+'"></div><div><label>Entry Number</label><input id="aleNo" placeholder="e.g. AG-001"></div><div><label>Debit</label><input id="aleDebit" type="number" min="0" step=".01" value="0"></div><div><label>Credit</label><input id="aleCredit" type="number" min="0" step=".01" value="0"></div></div><label>Details</label><input id="aleDetails" placeholder="Payment / ticket / service details"><label>Reference (optional)</label><input id="aleRef"><div class="actions"><button class="gold" onclick="agencyAddEntry()">Save Entry</button></div></div>';
  $('agencyStatementWrap').classList.remove('hidden');
 };
 window.agencyHideStatement=()=>{$('agencyStatementWrap').classList.add('hidden');};
 window.agencyAddEntry=async()=>{
  if(!selected||!can('add',selected.party_type))return msg('You do not have permission to add ledger entries.',true);
  const debit=Number($('aleDebit').value||0),credit=Number($('aleCredit').value||0),details=$('aleDetails').value.trim();
  if(!details||debit<0||credit<0||((debit>0)===(credit>0)))return msg('Enter details and exactly one positive Debit or Credit amount.',true);
  const data={branch_id:activeBranchId,party_id:selected.id,entry_date:$('aleDate').value||today(),entry_no:$('aleNo').value.trim()||('AP-'+Date.now()),details,debit,credit,currency:selected.currency,reference:$('aleRef').value.trim()||null};
  const res=await db.from('agency_party_ledger').insert(data);
  if(res.error)return msg(res.error.message,true);await load();window.agencyOpen(selected.id);msg('Ledger entry saved.');
 };
 window.agencyPrint=()=>{
  if(!selected)return;const rows=entries.filter(x=>x.party_id===selected.id&&(x.currency||'PKR')===selected.currency).sort((a,b)=>a.entry_date.localeCompare(b.entry_date));
  let run=(selected.opening_side==='credit'?-1:1)*Number(selected.opening_balance||0);
  const trs=rows.map(x=>{run+=Number(x.debit||0)-Number(x.credit||0);return '<tr><td>'+esc(x.entry_date)+'</td><td>'+esc(x.entry_no)+'</td><td>'+esc(x.details)+'</td><td>'+money(x.debit)+'</td><td>'+money(x.credit)+'</td><td>'+money(Math.abs(run))+' '+(run>0?'Dr':run<0?'Cr':'')+'</td></tr>';}).join('');
  const w=window.open('','_blank');if(!w)return msg('Allow pop-ups to print this statement.',true);
  w.document.write('<!doctype html><html><head><title>RAHI ELITE Statement</title><style>body{font:14px Arial;padding:24px;color:#172235}h2{color:#10233f}table{width:100%;border-collapse:collapse;margin-top:18px}th,td{border:1px solid #ccd3dc;padding:8px;text-align:left}th{background:#10233f;color:white}</style></head><body><h2>RAHI ELITE — '+partyTypeLabel(selected.party_type)+' Statement</h2><h3>'+esc(selected.name)+'</h3><p>'+esc(selected.agency_name||'')+' | '+esc(selected.mobile||selected.phone||'')+'</p><p>Opening: '+esc(selected.currency)+' '+money(selected.opening_balance)+' '+esc(selected.opening_side)+'</p><table><thead><tr><th>Date</th><th>Number</th><th>Details</th><th>Debit</th><th>Credit</th><th>Net Balance</th></tr></thead><tbody>'+trs+'</tbody></table><h3>Closing: '+esc(selected.currency)+' '+money(Math.abs(balance(selected)))+' '+(balance(selected)>0?'Dr':balance(selected)<0?'Cr':'')+'</h3><script>window.onload=()=>window.print();<\/script></body></html>');w.document.close();
 };
 window.refreshAgencyProfiles=()=>load();
 window.addEventListener('DOMContentLoaded',()=>{const b=document.querySelector('.side-label');if(b&&!$('agencyProfilesNav')){const nav=document.createElement('button');nav.id='agencyProfilesNav';nav.className='navbtn';nav.dataset.tab='agency';nav.innerHTML='<span class="navico">♧</span>Agency Profiles & Ledgers';nav.onclick=()=>showTab('agency');const customer=document.querySelector('[data-tab="customers"]');customer?.after(nav);}const app=$('app');if(app&&!$('agencyTab')){const section=document.createElement('section');section.id='agencyTab';section.className='panel hidden';section.innerHTML='<div class="topline"><h2>Agency Profiles & Ledgers</h2><button class="gold" onclick="agencyNew()">+ Add Profile</button></div><div class="actions"><select onchange="agencyFilter(this.value)"><option value="all">All Profiles</option><option value="agent">Agents</option><option value="company">Companies</option><option value="bank">Banks</option><option value="passenger">Passengers</option></select><input id="agencySearch" placeholder="Search profiles..." oninput="agencyFilter(\''+filter+'\')"></div><div id="agencyForm" class="formbox hidden"><h3 id="agencyFormTitle">Add Profile</h3><input id="agencyId" type="hidden"><div class="row"><div><label>Profile Type</label><select id="apType"><option value="agent">Agent</option><option value="company">Company</option><option value="bank">Bank</option><option value="passenger">Passenger</option></select></div><div><label>Name *</label><input id="apName"></div><div><label>Agency / Company Name</label><input id="apAgencyName"></div><div><label>Mobile</label><input id="apMobile"></div><div><label>Phone</label><input id="apPhone"></div><div><label>Email</label><input id="apEmail" type="email"></div><div><label>Passport</label><input id="apPassport"></div><div><label>CNIC</label><input id="apCnic"></div></div><label>Address</label><textarea id="apAddress"></textarea><div class="row"><div><label>Opening Balance</label><input id="apOpening" type="number" min="0" step=".01" value="0"></div><div><label>Opening Side</label><select id="apSide"><option value="debit">Debit (we receive)</option><option value="credit">Credit (we owe)</option></select></div><div><label>Currency</label><select id="apCurrency"><option>PKR</option><option>SAR</option><option>USD</option></select></div></div><label>Notes</label><textarea id="apNotes"></textarea><div class="actions"><button class="gold" onclick="agencySave()">Save Profile</button><button class="light" onclick="agencyCancel()">Cancel</button></div></div><div id="agencyMsg"></div><div class="tablewrap"><table><thead><tr><th>Name</th><th>Type</th><th>Contact</th><th>Balance</th><th>Actions</th></tr></thead><tbody id="agencyPartiesBody"></tbody></table></div><div id="agencyStatementWrap" class="hidden"><div id="agencyStatement"></div></div>';app.querySelector('main')?.append(section);}});
})();