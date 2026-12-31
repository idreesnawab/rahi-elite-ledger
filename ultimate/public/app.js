let csrfToken='';
const $=s=>document.querySelector(s);
async function api(path,body,method='POST'){const r=await fetch('/api'+path,{method,credentials:'same-origin',headers:{'Content-Type':'application/json',...(csrfToken?{'x-csrf-token':csrfToken}:{})},...(body?{body:JSON.stringify(body)}:{})});const d=await r.json().catch(()=>({error:'Unexpected server response'}));if(!r.ok)throw new Error(d.error||'Request failed');if(d.csrfToken)csrfToken=d.csrfToken;return d}
function show(user){$('#login').classList.add('hidden');$('#home').classList.remove('hidden');$('#welcome').textContent='Welcome, '+user.fullName}
async function init(){try{const h=await fetch('/api/health').then(r=>r.json());$('#health').textContent=h.database==='ready'?'System database ready':'System unavailable';const me=await api('/auth/me',null,'GET');show(me.user)}catch{ $('#health').textContent='Secure sign-in required'; }}
$('#loginForm').addEventListener('submit',async e=>{e.preventDefault();$('#loginError').textContent='';const f=new FormData(e.currentTarget);try{const d=await api('/auth/login',{email:f.get('email'),password:f.get('password')});show(d.user)}catch(err){$('#loginError').textContent=err.message}});
$('#logout').addEventListener('click',async()=>{try{await api('/auth/logout',{})}finally{csrfToken='';$('#home').classList.add('hidden');$('#login').classList.remove('hidden')}});
init();
