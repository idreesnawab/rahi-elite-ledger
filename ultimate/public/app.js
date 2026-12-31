let csrfToken='';
const $=s=>document.querySelector(s);
const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
async function api(path,body,method='GET'){const r=await fetch('/api'+path,{method,credentials:'same-origin',headers:{...(body?{'Content-Type':'application/json'}:{}),...(csrfToken?{'x-csrf-token':csrfToken}:{})},...(body?{body:JSON.stringify(body)}:{})});const d=await r.json().catch(()=>({error:'Unexpected server response'}));if(!r.ok)throw new Error(d.error||'Request failed');if(d.csrfToken)csrfToken=d.csrfToken;return d}
function message(id,text,bad=false){const el=$(id);el.textContent=text;el.style.color=bad?'#b42318':'#067647'}
function show(user){$('#login').classList.add('hidden');$('#setup').classList.add('hidden');$('#workspace').classList.remove('hidden');$('#identity').textContent=user.fullName+' · '+user.role.toUpperCase();$('#welcome').textContent='Welcome, '+user.fullName;loadDashboard()}
function table(headers,rows){if(!rows.length)return '<div class="empty">No records found.</div>';return '<table><thead><tr>'+headers.map(h=>'<th>'+h+'</th>').join('')+'</tr></thead><tbody>'+rows.join('')+'</tbody></table>'}
async function loadDashboard(){try{const d=await api('/owner/dashboard');$('#metrics').innerHTML=[['Active branches',d.metrics.branches],['Team members',d.metrics.staff],['Active staff',d.metrics.activeStaff],['Owner accounts',d.metrics.ownerAccounts]].map(([a,b])=>'<article class="metric"><span>'+a+'</span><strong>'+b+'</strong></article>').join('');$('#dashActivity').innerHTML=activityTable(d.recentActivity);$('#welcome').textContent=d.agencyName+' · Owner Dashboard'}catch(e){$('#dashActivity').textContent=e.message}}
function activityTable(items){return table(['Action','Performed by','Target','Date'],items.map(x=>'<tr><td>'+esc(x.event_type)+'</td><td>'+esc(x.actor_name||'System')+'</td><td>'+esc(x.target_type||'—')+'</td><td>'+esc(x.created_at)+'</td></tr>'))}
async function loadProfile(){const d=await api('/owner/profile');const f=$('#profileForm');for(const [k,v] of Object.entries(d.profile))if(f.elements[k])f.elements[k].value=v??''}
async function loadBranches(){const d=await api('/owner/branches');$('#branchList').innerHTML=table(['Code','Branch','Status','Action'],d.items.map(b=>'<tr><td>'+esc(b.code)+'</td><td>'+esc(b.name)+(b.isMain?' <span class="pill">Main</span>':'')+'</td><td><span class="pill '+(b.isActive?'':'off')+'">'+(b.isActive?'Active':'Inactive')+'</span></td><td>'+(b.isMain?'—':'<button class="table-action secondary" data-branch-toggle="'+b.id+'" data-active="'+b.isActive+'">'+(b.isActive?'Deactivate':'Activate')+'</button>')+'</td></tr>'));const active=d.items.filter(b=>b.isActive);$('#staffBranch').innerHTML=active.map(b=>'<option value="'+b.id+'">'+esc(b.name)+'</option>').join('')}
async function loadStaff(){const d=await api('/owner/staff');$('#staffList').innerHTML=table(['Name','Email','Role','Branch','Status','Action'],d.items.map(s=>'<tr><td>'+esc(s.fullName)+'</td><td>'+esc(s.email)+'</td><td>'+esc(s.role)+'</td><td>'+esc(s.branchName||'—')+'</td><td><span class="pill '+(s.isActive?'':'off')+'">'+(s.isActive?'Active':'Inactive')+'</span></td><td><button class="table-action secondary" data-staff-toggle="'+s.id+'" data-active="'+s.isActive+'">'+(s.isActive?'Deactivate':'Activate')+'</button></td></tr>'))}
async function loadAudit(){const d=await api('/owner/audit');$('#auditList').innerHTML=activityTable(d.items)}
async function openView(name){document.querySelectorAll('.view').forEach(x=>x.classList.add('hidden'));$('#view-'+name).classList.remove('hidden');document.querySelectorAll('.nav[data-view]').forEach(x=>x.classList.toggle('active',x.dataset.view===name));try{if(name==='profile')await loadProfile();if(name==='branches')await loadBranches();if(name==='staff'){await loadBranches();await loadStaff()}if(name==='activity')await loadAudit();if(name==='travel')await loadTravel();if(name==='dashboard')await loadDashboard()}catch(e){alert(e.message)}}
document.querySelectorAll('.nav[data-view]').forEach(b=>b.addEventListener('click',()=>openView(b.dataset.view)));
$('#setupForm').addEventListener('submit',async e=>{e.preventDefault();const f=new FormData(e.currentTarget);try{const d=await api('/auth/bootstrap',{token:f.get('token'),fullName:f.get('fullName'),email:f.get('email'),password:f.get('password')},'POST');csrfToken=d.csrfToken;show(d.user)}catch(err){$('#setupError').textContent=err.message}});
$('#loginForm').addEventListener('submit',async e=>{e.preventDefault();$('#loginError').textContent='';const f=new FormData(e.currentTarget);try{const d=await api('/auth/login',{email:f.get('email'),password:f.get('password')},'POST');csrfToken=d.csrfToken;show(d.user)}catch(err){$('#loginError').textContent=err.message}});
$('#logout').addEventListener('click',async()=>{try{await api('/auth/logout',{},'POST')}finally{csrfToken='';$('#workspace').classList.add('hidden');$('#login').classList.remove('hidden')}});
$('#profileForm').addEventListener('submit',async e=>{e.preventDefault();const f=new FormData(e.currentTarget);const body=Object.fromEntries(f.entries());try{await api('/owner/profile',body,'PUT');message('#profileMessage','Agency profile saved.')}catch(err){message('#profileMessage',err.message,true)}});
$('#branchForm').addEventListener('submit',async e=>{e.preventDefault();const f=new FormData(e.currentTarget);try{await api('/owner/branches',{code:f.get('code'),name:f.get('name')},'POST');e.currentTarget.reset();message('#branchMessage','Branch created.');await loadBranches()}catch(err){message('#branchMessage',err.message,true)}});
$('#staffForm').addEventListener('submit',async e=>{e.preventDefault();const f=new FormData(e.currentTarget);try{await api('/owner/staff',{fullName:f.get('fullName'),email:f.get('email'),role:f.get('role'),branchId:f.get('branchId'),password:f.get('password')},'POST');e.currentTarget.reset();message('#staffMessage','Staff account created. Temporary password must be shared privately.');await loadStaff()}catch(err){message('#staffMessage',err.message,true)}});
document.addEventListener('click',async e=>{const b=e.target.closest('[data-branch-toggle]');if(b){try{await api('/owner/branches/'+b.dataset.branchToggle,{isActive:b.dataset.active!=='true'},'PATCH');await loadBranches()}catch(err){alert(err.message)}return}const s=e.target.closest('[data-staff-toggle]');if(s){try{await api('/owner/staff/'+s.dataset.staffToggle,{isActive:s.dataset.active!=='true'},'PATCH');await loadStaff()}catch(err){alert(err.message)}}});
$('#refreshDashboard').addEventListener('click',loadDashboard);

const serviceLabels={umrah:'Umrah',hajj:'Hajj',visa:'Visa',ticket:'Air Ticket',hotel:'Hotel',transport:'Transport',tour:'Tour'};
const statusLabels={pending:'Pending',processing:'Processing',confirmed:'Confirmed',completed:'Completed',cancelled:'Cancelled',on_hold:'On hold'};
let travelMeta=null;
async function loadTravel(){
 travelMeta=await api('/travel/meta');
 $('#travelType').innerHTML=travelMeta.serviceTypes.map(x=>'<option value="'+x+'">'+serviceLabels[x]+'</option>').join('');
 $('#travelStatus').innerHTML=travelMeta.statuses.map(x=>'<option value="'+x+'">'+statusLabels[x]+'</option>').join('');
 $('#travelFilterType').innerHTML='<option value="">All services</option>'+travelMeta.serviceTypes.map(x=>'<option value="'+x+'">'+serviceLabels[x]+'</option>').join('');
 $('#travelFilterStatus').innerHTML='<option value="">All statuses</option>'+travelMeta.statuses.map(x=>'<option value="'+x+'">'+statusLabels[x]+'</option>').join('');
 $('#travelBranch').innerHTML=travelMeta.branches.map(b=>'<option value="'+b.id+'">'+esc(b.name)+'</option>').join('');
 $('#travelBranchWrap').classList.toggle('hidden',!travelMeta.branches.length||travelMeta.branches.length===1&&travelMeta.branches[0].id!==undefined&&travelMeta.branches[0].code==='');
 $('#travelForm').classList.toggle('hidden',!travelMeta.canWrite);
 $('#travelSubmit').disabled=!travelMeta.canWrite;
 await fetchTravelList();
}
async function fetchTravelList(){
 const params=new URLSearchParams();if($('#travelFilterType').value)params.set('type',$('#travelFilterType').value);if($('#travelFilterStatus').value)params.set('status',$('#travelFilterStatus').value);if($('#travelSearch').value.trim())params.set('q',$('#travelSearch').value.trim());
 const d=await api('/travel?'+params.toString());
 $('#travelList').innerHTML=table(['Service','Customer','Reference / Provider','Route','Dates','Pax','Status','Actions'],d.items.map(x=>{
 const route=[x.origin,x.destination].filter(Boolean).map(esc).join(' → ')||'—';
 const dates=[x.startDate,x.endDate].filter(Boolean).map(esc).join(' – ')||'—';
 const status=travelMeta.canWrite?'<select class="case-status" data-case-id="'+x.id+'">'+travelMeta.statuses.map(s=>'<option value="'+s+'" '+(x.status===s?'selected':'')+'>'+statusLabels[s]+'</option>').join('')+'</select>':'<span class="pill '+(['cancelled','on_hold'].includes(x.status)?'off':'')+'">'+statusLabels[x.status]+'</span>';
 return '<tr><td><strong>'+serviceLabels[x.serviceType]+'</strong><div class="subtext">'+esc(x.details.slice(0,90))+'</div></td><td>'+esc(x.customerName)+'<div class="subtext">'+esc(x.customerPhone)+'</div></td><td>'+esc(x.referenceNo||'—')+'<div class="subtext">'+esc(x.providerName)+'</div></td><td>'+route+'</td><td>'+dates+'</td><td>'+x.passengerCount+'</td><td>'+status+'</td><td>'+(travelMeta.canWrite?'<button class="table-action danger" data-case-archive="'+x.id+'">Archive</button>':'—')+'</td></tr>';
 }));
}
$('#travelForm').addEventListener('submit',async e=>{
 e.preventDefault();const f=new FormData(e.currentTarget);
 const body={serviceType:f.get('serviceType'),customerName:f.get('customerName'),customerPhone:f.get('customerPhone'),referenceNo:f.get('referenceNo'),providerName:f.get('providerName'),origin:f.get('origin'),destination:f.get('destination'),startDate:f.get('startDate')||null,endDate:f.get('endDate')||null,passengerCount:Number(f.get('passengerCount')),status:f.get('status'),details:f.get('details'),internalNotes:f.get('internalNotes')};
 if(travelMeta.branches.length>1||travelMeta.branches[0]?.code==='MAIN-001')body.branchId=f.get('branchId');
 try{await api('/travel',body,'POST');e.currentTarget.reset();$('#travelForm [name=passengerCount]').value=1;message('#travelMessage','Travel record saved.');await fetchTravelList()}catch(err){message('#travelMessage',err.message,true)}
});
$('#applyTravelFilter').addEventListener('click',()=>fetchTravelList().catch(e=>alert(e.message)));
$('#refreshTravel').addEventListener('click',()=>loadTravel().catch(e=>alert(e.message)));
$('#travelList').addEventListener('change',async e=>{const s=e.target.closest('.case-status');if(!s)return;try{await api('/travel/'+s.dataset.caseId,{status:s.value},'PATCH');message('#travelMessage','Travel status updated.');await fetchTravelList()}catch(err){alert(err.message)}});
$('#travelList').addEventListener('click',async e=>{const b=e.target.closest('[data-case-archive]');if(!b)return;if(!confirm('Archive this travel record?'))return;try{await api('/travel/'+b.dataset.caseArchive,{},'DELETE');await fetchTravelList()}catch(err){alert(err.message)}});

async function init(){try{const h=await fetch('/api/health').then(r=>r.json());$('#health').textContent=h.database==='ready'?'Database ready':'System unavailable';if(!h.ownerConfigured){$('#setup').classList.remove('hidden');$('#login').classList.add('hidden');return}const me=await api('/auth/me');csrfToken=me.csrfToken||'';show(me.user)}catch{$('#health').textContent='Secure sign-in required'}}
init();