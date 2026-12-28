'use strict';
const fs=require('fs');
const source=fs.readFileSync('offline-db.js','utf8');
const required=[
 "DB_VERSION=3",
 "function compareFilter(row,column,operator,value)",
 "if(o.type==='neq'||o.type==='gt'||o.type==='gte'||o.type==='lt'||o.type==='lte')",
 "if(o.type==='match')",
 "if(o.type==='filter')",
 "if(o.type==='or')",
 "if(prop==='range')",
 "if(prop==='rpc')",
 "No changes were made."
];
for(const token of required)if(!source.includes(token))throw new Error('Offline DB requirement missing: '+token);
console.log('Offline DB static safeguards passed.');
