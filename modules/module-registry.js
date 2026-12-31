/* RAHI ELITE module registry — presentation lifecycle only.
 * Authentication, branch scope and permissions remain enforced by V11/Supabase.
 */
(function (root) {
  'use strict';
  const modules = new Map();
  const listeners = new Set();
  let activeId = null;
  function register(definition) {
    if (!definition || typeof definition.id !== 'string' || !/^[a-z][a-z0-9_-]*$/.test(definition.id)) {
      throw new TypeError('A module needs a valid lowercase id.');
    }
    if (modules.has(definition.id)) throw new Error('Module already registered: ' + definition.id);
    const item = Object.freeze({
      id: definition.id,
      label: String(definition.label || definition.id),
      group: String(definition.group || 'workspace'),
      permission: String(definition.permission || definition.id),
      description: String(definition.description || ''),
      legacyTab: definition.legacyTab || definition.id
    });
    modules.set(item.id, item);
    return item;
  }
  function get(id) { return modules.get(id) || null; }
  function list() { return Array.from(modules.values()); }
  function subscribe(listener) {
    if (typeof listener !== 'function') throw new TypeError('Listener must be a function.');
    listeners.add(listener);
    return () => listeners.delete(listener);
  }
  function activate(id) {
    if (!modules.has(id)) return false;
    activeId = id;
    const event = Object.freeze({ id, module: modules.get(id) });
    listeners.forEach(fn => { try { fn(event); } catch (error) { setTimeout(() => { throw error; }, 0); } });
    root.dispatchEvent?.(new CustomEvent('rahi:module-activated', { detail: event }));
    return true;
  }
  [
    ['dashboard','Dashboard','overview','dashboard'],
    ['customers','Customers','sales','customers'],
    ['crm','CRM & Enquiries','sales','customers'],
    ['quotesdocs','Quotes & Documents','sales','bookings'],
    ['stafftasks','Staff Tasks','administration','staff_tasks'],
    ['transactions','Transactions','finance','transactions'],
    ['vouchers','Vouchers','finance','vouchers'],
    ['bookings','Bookings','operations','bookings'],
    ['serviceops','Hotel & Transport','operations','bookings'],
    ['tickets','Air Tickets','operations','tickets'],
    ['visas','Visas','operations','visas'],
    ['transfers','Branch Transfers','administration','transfers'],
    ['umrah','Umrah Cases','operations','umrah_cases'],
    ['suppliers','Suppliers','finance','suppliers'],
    ['invoices','Invoices / Receipts','finance','invoices'],
    ['cashbook','Cashbook / Ledger','finance','cashbook'],
    ['currency','Multi-Currency','finance','currency_rates'],
    ['reports','Reports','insights','reports'],
    ['reconciliation','Accounting Reconciliation','finance','reports'],
    ['backup','Backup','administration','backup'],
    ['team','Team Access','administration','team']
  ].forEach(([id,label,group,permission]) => register({id,label,group,permission}));
  root.RahiModules = Object.freeze({
    register, get, list, subscribe, activate,
    get activeId() { return activeId; },
    version: 1
  });
})(window);
