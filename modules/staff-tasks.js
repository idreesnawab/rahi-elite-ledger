/* Phase F — staff task workspace and owner overview. */
(function(){
'use strict';
const el=id=>document.getElementById(id),safe=window.RahiServices.escapeHtml;
let taskRows=[],teamRows=[],activityRows=[],editingTaskId=null,nameMap=new Map();
const fmt=n=>Number(n||0).toLocaleString('en-PK',{maximumFractionDigits:2});
const dateNow=()=>new Date().toISOString().slice(0,10);
function can(action){return typeof v11ClientCan==='function'&&v11ClientCan('staff_tasks',action);}
function moneySummary(){const by={};(transactions||[]).forEach(t=>{const c=t.currency||'PKR';by[c]??={income:0,expense:0};if(String(t.type).toLowerCase()==='income')by[c].income+=Number(t.amount||0);if(String(t.type).toLowerCase()==='expense')by[c].expense+=Number(t.amount||0);});return by;}
function renderOwnerOverview(){
 const host=el('ownerOverview');if(!host)return;host.classList.toggle('hidden',v11Role!=='owner');if(v11Role!=='owner')return;
 const totals=moneySummary(),booked=(bookings||[]).length,open=(bookings||[]).filter(x=>!['completed','cancelled','closed'].includes(String(x.status||'').toLowerCase())).length;
 const cards=Object.entries(totals).sort(([a],[b])=>a.localeCompare(b)).map(([c,v])=>'<div class="stat"><small>'+safe(c)+' income / expenses</small><strong>'+fmt(v.income)+' / '+fmt(v.expense)+'</strong><div class="muted">Net '+fmt(v.income-v.expense)+' '+safe(c)+'</div></div>').join('');
 host.innerHTML='<div class="topline"><div><h3>Owner Business Overview</h3><div class="muted">Live branch snapshot • financial totals are grouped by currency and sourced from posted transactions only.</div></div><button class="light no-print" onclick="loadStaffTasks()">Refresh Overview</button></div><div class="grid"><div class="stat"><small>Customers</small><strong>'+((customers||[]).length)+'</strong></div><div class="stat"><small>Bookings</small><strong>'+booked+'</strong></div><div class="stat"><small>Open Bookings</small><strong>'+open+'</strong></div><div class="stat"><small>Open Tasks</small><strong>'+taskRows.filter(t=>!['done','cancelled'].includes(t.status)).length+'</strong></div>'+cards+'</div><p class="hint">PKR, SAR and USD are never combined. Quotation totals are not counted as income. Bookings and customer counts are operational indicators, not revenue.</p>';
}
async function loadStaffTasks(){
 if(!activeBranchId)return;
 const [tasks,members,activity]=await Promise.all([
  db.from('staff_tasks').select('*').eq('branch_id',activeBranchId).order('due_date',{ascending:true}),
  v11Role==='owner'||v11Role==='manager'?db.from('branch_memberships').select('user_id,role,is_active').eq('branch_id',activeBranchId).eq('is_active',true):Promise.resolve({data:[],error:null}),
  db.from('staff_task_activity').select('*').eq('branch_id',activeBranchId).order('created_at',{ascending:false}).limit(20)
 ]);
 if(tasks.error)return message('Tasks could not be loaded: '+tasks.error.message,true);
 if(members.error)return message('Team list could not be loaded: '+members.error.message,true);if(activity.error)return message('Task activity could not be loaded: '+activity.error.message,true);
 taskRows=tasks.data||[];teamRows=members.data||[];activityRows=activity.data||[];
 const ids=[...new Set(teamRows.map(x=>x.user_id).concat(taskRows.map(x=>x.assigned_to),activityRows.map(x=>x.actor_id)))];
 const profiles=ids.length?await db.from('profiles').select('id,full_name').in('id',ids):{data:[],error:null};
 if(profiles.error)return message('Staff names could not be loaded: '+profiles.error.message,true);
 nameMap=new Map((profiles.data||[]).map(x=>[x.id,x.full_name||'Team member']));
 renderOwnerOverview();renderTasks(nameMap);fillAssignees(nameMap);renderTaskActivity();
}
function fillAssignees(names){const s=el('taskAssignee');if(!s)return;s.innerHTML='<option value="">Select staff member</option>'+teamRows.map(m=>'<option value="'+safe(m.user_id)+'">'+safe(names.get(m.user_id)||'Team member')+' · '+safe(m.role)+'</option>').join('');}
function renderTasks(names=nameMap){
 const q=(el('taskSearch')?.value||'').toLowerCase(),filter=el('taskFilter')?.value||'all';
 const rows=taskRows.filter(t=>(filter==='all'||t.status===filter)&&[t.title,t.description,names.get(t.assigned_to)].some(x=>String(x||'').toLowerCase().includes(q)));
 el('staffTasksBody').innerHTML=rows.map(t=>'<tr><td>'+safe(t.title)+'</td><td>'+safe(names.get(t.assigned_to)||'Assigned staff')+'</td><td>'+safe(t.due_date||'—')+'</td><td>'+safe(t.priority)+'</td><td><span class="pill">'+safe(t.status)+'</span></td><td><div class="actions">'+(can('edit')||t.assigned_to===v11User.id?'<button class="light" onclick="advanceStaffTask(\''+t.id+'\')">Update Status</button>':'')+(can('edit')?'<button onclick="editStaffTask(\''+t.id+'\')">Edit</button>':'')+(can('edit')&&t.status!=='cancelled'?'<button class="danger" onclick="deleteStaffTask(\''+t.id+'\')">Cancel Task</button>':'')+'</div></td></tr>').join('')||'<tr><td colspan="6">No tasks found.</td></tr>';
 el('taskCount').textContent=taskRows.length;el('taskOpenCount').textContent=taskRows.filter(t=>!['done','cancelled'].includes(t.status)).length;el('taskOverdueCount').textContent=taskRows.filter(t=>t.due_date&&t.due_date<dateNow()&&!['done','cancelled'].includes(t.status)).length;el('taskDoneCount').textContent=taskRows.filter(t=>t.status==='done').length;
 const due=taskRows.filter(t=>t.due_date&&t.due_date<=dateNow()&&!['done','cancelled'].includes(t.status)).sort((a,b)=>a.due_date.localeCompare(b.due_date));
 el('taskDueBody').innerHTML=due.map(t=>'<tr><td>'+safe(t.due_date)+'</td><td>'+safe(t.title)+'</td><td>'+safe(names.get(t.assigned_to)||'Assigned staff')+'</td><td>'+safe(t.status)+'</td></tr>').join('')||'<tr><td colspan="4">No overdue or due-today tasks.</td></tr>';
}
function renderTaskActivity(){const host=el('taskActivityBody');if(!host)return;host.innerHTML=activityRows.map(a=>{const t=taskRows.find(x=>x.id===a.task_id);return '<tr><td>'+safe(new Date(a.created_at).toLocaleString())+'</td><td>'+safe(t?.title||a.details?.title||'Task')+'</td><td>'+safe(nameMap.get(a.actor_id)||'Team member')+'</td><td>'+safe(a.action.replace('_',' '))+'</td><td>'+safe(a.details?.status||'—')+'</td></tr>';}).join('')||'<tr><td colspan="5">No activity recorded yet.</td></tr>';}
function newStaffTask(){if(!can('add'))return message('Task assignment permission required.',true);editingTaskId=null;el('taskTitle').value='';el('taskDescription').value='';el('taskAssignee').value='';el('taskDue').value='';el('taskPriority').value='normal';el('taskStatus').value='open';el('staffTaskFormTitle').textContent='Assign New Task';el('staffTaskForm').classList.remove('hidden');}
function editStaffTask(id){if(!can('edit'))return;const t=taskRows.find(x=>x.id===id);if(!t)return;editingTaskId=id;el('taskTitle').value=t.title;el('taskDescription').value=t.description||'';el('taskAssignee').value=t.assigned_to;el('taskDue').value=t.due_date||'';el('taskPriority').value=t.priority;el('taskStatus').value=t.status;el('staffTaskFormTitle').textContent='Edit Task';el('staffTaskForm').classList.remove('hidden');}
async function saveStaffTask(){
 const title=el('taskTitle').value.trim(),assigned_to=el('taskAssignee').value,due_date=el('taskDue').value||null;
 if(!title||!assigned_to)return message('Enter a task title and select an active employee.',true);
 const row={title,description:el('taskDescription').value.trim()||null,assigned_to,due_date,priority:el('taskPriority').value,status:el('taskStatus').value,updated_at:new Date().toISOString(),...(!editingTaskId?{branch_id:activeBranchId,created_by:v11User.id}:{})};
 const result=editingTaskId?await db.from('staff_tasks').update(row).eq('id',editingTaskId).eq('branch_id',activeBranchId):await db.from('staff_tasks').insert(row);
 if(result.error)return message('Task could not be saved: '+result.error.message,true);
 el('staffTaskForm').classList.add('hidden');await loadStaffTasks();message('Task saved successfully.');
}
function advanceStaffTask(id){const t=taskRows.find(x=>x.id===id);if(!t||t.status==='cancelled')return;const states=['open','in_progress','blocked','done'];const next=states[(states.indexOf(t.status)+1)%states.length];if(!confirm('Change task status to '+next.replace('_',' ')+'?'))return;updateTaskStatus(id,next);}
async function updateTaskStatus(id,status){const {error}=await db.from('staff_tasks').update({status,updated_at:new Date().toISOString()}).eq('id',id).eq('branch_id',activeBranchId);if(error)return message('Task status update failed: '+error.message,true);await loadStaffTasks();message('Task status updated.');}
async function deleteStaffTask(id){if(!can('edit')||!confirm('Cancel this task? The task and its activity history will be kept.'))return;const {error}=await db.from('staff_tasks').update({status:'cancelled',updated_at:new Date().toISOString()}).eq('id',id).eq('branch_id',activeBranchId);if(error)return message(error.message,true);await loadStaffTasks();message('Task cancelled. Its history has been preserved.');}
function cancelStaffTask(){el('staffTaskForm').classList.add('hidden');}
function printStaffTasks(){const w=window.open('','_blank');if(!w)return message('Allow pop-ups to print task report.',true);w.document.write('<!doctype html><html><head><title>Staff Task Report</title><style>body{font:14px Arial;padding:25px;color:#10233f}table{width:100%;border-collapse:collapse}td,th{padding:8px;border:1px solid #ddd;text-align:left}h1{border-bottom:3px solid #b8862b;padding-bottom:12px}</style></head><body><h1>RAHI ELITE — Staff Task Report</h1><table><tr><th>Task</th><th>Assigned to</th><th>Due</th><th>Priority</th><th>Status</th></tr>'+el('staffTasksBody').innerHTML+'</table><script>window.onload=()=>window.print();<\/script></body></html>');w.document.close();}
Object.assign(window,{loadStaffTasks,renderTasks,newStaffTask,editStaffTask,saveStaffTask,cancelStaffTask,advanceStaffTask,deleteStaffTask,printStaffTasks});
})();
