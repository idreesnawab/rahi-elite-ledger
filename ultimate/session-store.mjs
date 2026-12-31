export function createSQLiteSessionStore(Store, db) {
  db.exec(`
    CREATE TABLE IF NOT EXISTS web_sessions (
      sid TEXT PRIMARY KEY,
      sess TEXT NOT NULL,
      expire INTEGER NOT NULL
    );
    CREATE INDEX IF NOT EXISTS idx_web_sessions_expire ON web_sessions(expire);
  `);
  const read = db.prepare('SELECT sess, expire FROM web_sessions WHERE sid=?');
  const put = db.prepare('INSERT INTO web_sessions(sid,sess,expire) VALUES (?,?,?) ON CONFLICT(sid) DO UPDATE SET sess=excluded.sess, expire=excluded.expire');
  const remove = db.prepare('DELETE FROM web_sessions WHERE sid=?');
  const expiry = value => {
    const cookie = value?.cookie || {};
    const explicit = cookie.expires ? new Date(cookie.expires).getTime() : NaN;
    const maxAge = Number(cookie.maxAge);
    return Number.isFinite(explicit) ? explicit : Date.now() + (Number.isFinite(maxAge) && maxAge > 0 ? maxAge : 8 * 60 * 60 * 1000);
  };
  return new class extends Store {
    get(sid, callback) {
      try {
        const row = read.get(sid);
        if (!row) return callback(null, null);
        if (row.expire <= Date.now()) {
          remove.run(sid);
          return callback(null, null);
        }
        return callback(null, JSON.parse(row.sess));
      } catch (error) { return callback(error); }
    }
    set(sid, value, callback = () => {}) {
      try {
        put.run(sid, JSON.stringify(value), expiry(value));
        callback(null);
      } catch (error) { callback(error); }
    }
    touch(sid, value, callback = () => {}) {
      try {
        db.prepare('UPDATE web_sessions SET expire=?, sess=? WHERE sid=?').run(expiry(value), JSON.stringify(value), sid);
        callback(null);
      } catch (error) { callback(error); }
    }
    destroy(sid, callback = () => {}) {
      try { remove.run(sid); callback(null); } catch (error) { callback(error); }
    }
    clear(callback = () => {}) {
      try { db.prepare('DELETE FROM web_sessions').run(); callback(null); } catch (error) { callback(error); }
    }
    length(callback) {
      try { callback(null, db.prepare('SELECT COUNT(*) AS count FROM web_sessions WHERE expire>?').get(Date.now()).count); }
      catch (error) { callback(error); }
    }
    all(callback) {
      try {
        const rows = db.prepare('SELECT sess FROM web_sessions WHERE expire>?').all(Date.now());
        callback(null, rows.map(row => JSON.parse(row.sess)));
      } catch (error) { callback(error); }
    }
  }();
}
