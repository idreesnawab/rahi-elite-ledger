import assert from 'node:assert/strict';
import fs from 'node:fs';
const html=fs.readFileSync('index.html','utf8'),offline=fs.readFileSync('offline-db.js','utf8'),module=fs.readFileSync('modules/staff-tasks.js','utf8'),migration=fs.readFileSync('supabase/migrations/20261230240000_staff_tasks_owner_dashboard.sql','utf8'),worker=fs.readFileSync('service-worker.js','utf8');
for(const token of ['data-tab="stafftasks"','id="stafftasksTab"','id="staffTaskForm"','id="ownerOverview"','id="staffTasksBody"'])assert.ok(html.includes(token),'Phase F UI missing: '+token);
for(const token of ['function loadStaffTasks','function saveStaffTask','function updateTaskStatus','function renderOwnerOverview','function printStaffTasks','function renderTaskActivity'])assert.ok(module.includes(token),'Phase F feature missing: '+token);
for(const token of ['staff_tasks','staff_task_activity','v11_has_permission','staff_tasks_select','staff_task_activity_select','status_changed'])assert.ok(migration.includes(token),'Phase F database/security missing: '+token);
for(const token of ['staff_tasks','DB_VERSION=7'])assert.ok(offline.includes(token),'Phase F offline store missing: '+token);
assert.ok(worker.includes('./modules/staff-tasks.js'),'Phase F module not precached');
console.log('Phase F staff tasks, activity audit, owner dashboard and offline integration static checks passed.');
