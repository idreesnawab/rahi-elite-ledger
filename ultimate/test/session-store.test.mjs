import test from 'node:test';
import assert from 'node:assert/strict';
import Database from 'better-sqlite3';
import session from 'express-session';
import { createSQLiteSessionStore } from '../session-store.mjs';

const invoke = (store, method, ...args) => new Promise((resolve, reject) => {
  store[method](...args, (error, value) => error ? reject(error) : resolve(value));
});

test('SQLite session store persists, reads, touches and destroys sessions', async () => {
  const db = new Database(':memory:');
  const store = createSQLiteSessionStore(session.Store, db);
  const value = { userId: 'owner-1', cookie: { maxAge: 60000 } };
  await invoke(store, 'set', 'sid-1', value);
  assert.deepEqual(await invoke(store, 'get', 'sid-1'), value);
  assert.equal(await invoke(store, 'length'), 1);
  const all = await invoke(store, 'all');
  assert.equal(all.length, 1);
  await invoke(store, 'touch', 'sid-1', { ...value, cookie: { maxAge: 120000 } });
  assert.deepEqual(await invoke(store, 'get', 'sid-1'), { ...value, cookie: { maxAge: 120000 } });
  await invoke(store, 'destroy', 'sid-1');
  assert.equal(await invoke(store, 'get', 'sid-1'), null);
  assert.equal(await invoke(store, 'length'), 0);
  db.close();
});

test('SQLite session store expires old sessions and clears records', async () => {
  const db = new Database(':memory:');
  const store = createSQLiteSessionStore(session.Store, db);
  await invoke(store, 'set', 'expired', { userId: 'old', cookie: { expires: new Date(Date.now() - 1000).toISOString() } });
  assert.equal(await invoke(store, 'get', 'expired'), null);
  await invoke(store, 'set', 'active', { userId: 'current', cookie: { maxAge: 60000 } });
  await invoke(store, 'clear');
  assert.equal(await invoke(store, 'length'), 0);
  db.close();
});
