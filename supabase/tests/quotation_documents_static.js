import assert from 'node:assert/strict';
import fs from 'node:fs';
const html=fs.readFileSync('index.html','utf8'),offline=fs.readFileSync('offline-db.js','utf8'),featureSource=fs.readFileSync('modules/document-center.js','utf8'),migration=fs.readFileSync('supabase/migrations/20261230233000_quotations_private_documents.sql','utf8'),worker=fs.readFileSync('service-worker.js','utf8');
for(const token of ['data-tab="quotesdocs"','id="quotesdocsTab"','id="travelQuoteForm"','id="agencyDocumentForm"','travel_quotes','agency_documents'])assert.ok(html.includes(token),'Phase E UI integration missing: '+token);
for(const token of ['function saveTravelQuote','function convertTravelQuote','function printTravelQuote','function saveAgencyDocument','function openAgencyDocument','createSignedUrl','rahi-private-documents','No accounting entry was created'])assert.ok(featureSource.includes(token),'Phase E function missing: '+token);
for(const token of ['travel_quotes','agency_documents','DB_VERSION=7'])assert.ok(offline.includes(token),'Phase E offline store missing: '+token);
for(const token of ['travel_quotes_select','agency_documents_select','enable row level security','public=false','v11_has_permission','file_size_limit'])assert.ok(migration.includes(token),'Phase E security missing: '+token);
assert.ok(worker.includes('./modules/document-center.js'),'Phase E module not precached');
console.log('Phase E quotation, document metadata, private storage and offline integration static checks passed.');
