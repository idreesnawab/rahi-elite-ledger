const fs=require('fs');
const app=fs.readFileSync('index.html','utf8'),module=fs.readFileSync('agency-profiles.js','utf8'),offline=fs.readFileSync('offline-db.js','utf8'),sql=fs.readFileSync('supabase/migrations/202612310001_agency_profiles_ledgers.sql','utf8'),sw=fs.readFileSync('service-worker.js','utf8');
for(const token of ['agency-profiles.js','data-tab=\'agency\'','agencyTab'])if(!app.includes(token))throw new Error('App integration missing '+token);
for(const token of ['dataset.tab=\'agency\'','agencyTab','agent','company','bank','passenger','agency_party_ledger','Print / PDF','Net Balance','agencySave','agencyAddEntry'])if(!module.includes(token))throw new Error('Agency module feature missing '+token);
for(const token of ['agency_parties','agency_party_ledger','DB_VERSION=4'])if(!offline.includes(token))throw new Error('Offline support missing '+token);
for(const token of ['enable row level security','v11_has_permission','foreign key (party_id,branch_id)','agency_party_ledger_one_side'])if(!sql.toLowerCase().includes(token))throw new Error('Migration safety missing '+token);
if(!sw.includes('agency-profiles.js'))throw new Error('Agency module is not cached for offline app shell');
console.log('Agency profiles static checks passed.');
