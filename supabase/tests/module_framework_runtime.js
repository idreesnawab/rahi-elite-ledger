'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const events = [];
const context = {
  window: { dispatchEvent: event => events.push(event) },
  CustomEvent: function(type, init) { this.type = type; this.detail = init.detail; },
  setTimeout,
  Intl,
  Date,
  Math,
  String
};
vm.runInNewContext(fs.readFileSync('modules/module-registry.js','utf8'), context, {filename:'module-registry.js'});
vm.runInNewContext(fs.readFileSync('modules/shared-services.js','utf8'), context, {filename:'shared-services.js'});
const registry = context.window.RahiModules;
assert.equal(registry.version, 1);
assert.ok(registry.list().length >= 16);
assert.equal(registry.get('customers').permission, 'customers');
assert.equal(registry.activate('not-a-module'), false);
let notified = null;
const unsubscribe = registry.subscribe(event => { notified = event.id; });
assert.equal(registry.activate('customers'), true);
assert.equal(registry.activeId, 'customers');
assert.equal(notified, 'customers');
assert.equal(events.at(-1).type, 'rahi:module-activated');
unsubscribe();
assert.throws(() => registry.register({id:'customers'}), /already registered/);
const services = context.window.RahiServices;
assert.equal(services.escapeHtml('<script>'), '&lt;script&gt;');
assert.match(services.uuid(), /^[0-9a-f-]{36}$/i);
assert.equal(services.localDate(new Date('2026-12-30T12:00:00')), '2026-12-30');
assert.equal(services.formatDate('2026-12-30'), '30 Dec 2026');
console.log('RAHI module framework runtime tests: PASS');
