// Checks database.rules.json against the writes the app makes and the ones it must refuse.
// From app/ (needs Java and Node):
//   npx firebase-tools emulators:exec --only database --project demo-samvargani "node test/rules/database_rules_test.mjs"
const base = `http://${process.env.FIREBASE_DATABASE_EMULATOR_HOST}`;
const url = (path) => `${base}/${path}.json?ns=demo-samvargani`;
const admin = { Authorization: 'Bearer owner' };
const today = Math.floor(Date.now() / 86400000);
const uuid = () => crypto.randomUUID();
const daily = (extra = {}) => ({
  name: 'अरुण', score: 3, UTC: { '.sv': 'timestamp' }, local: '2027-01-01 09:10:11.123456', ...extra,
});
let failed = 0;

async function check(label, allowed, method, path, body, headers = {}) {
  const res = await fetch(url(path), { method, headers, body: body === undefined ? undefined : JSON.stringify(body) });
  const ok = allowed ? res.status === 200 : res.status === 401;
  if (!ok) failed++;
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${allowed ? 'allow' : 'deny '} ${label} (${res.status})`);
}

const u = uuid(), p = uuid();
// What the app does.
for (const d of [-2, -1, 0, 1]) await check(`daily score, day ${d}`, true, 'PUT', `leaderboard/${today + d}/${u}`, daily());
await check('local time without microseconds', true, 'PUT', `leaderboard/${today}/${uuid()}`, daily({ local: '2027-01-01 09:10:11.123' }));
await check('long Hindi name', true, 'PUT', `leaderboard/${today}/${uuid()}`, daily({ name: 'क्षि'.repeat(30) }));
await check('first practice level', true, 'PUT', `leaderboard/practice/${p}`, { name: 'A', level: 5 });
await check('next practice level', true, 'PUT', `leaderboard/practice/${p}`, { name: 'A', level: 6 });
await check('read daily leaderboard', true, 'GET', `leaderboard/${today}`);
await check('read practice leaderboard', true, 'GET', 'leaderboard/practice');
await check('read wotd', true, 'GET', 'wotd');
await check('sheet sync (service account) writes wotd', true, 'PUT', `wotd/${today}`, { answer: 'दावत', meaning: 'निमंत्रण' }, admin);

// Structure.
await check('wipe database', false, 'DELETE', '');
await check('wipe leaderboard', false, 'DELETE', 'leaderboard');
await check('replace leaderboard', false, 'PUT', 'leaderboard', { junk: 1 });
await check('wipe one day', false, 'DELETE', `leaderboard/${today}`);
await check('wipe practice', false, 'DELETE', 'leaderboard/practice');
await check('new top-level table', false, 'PUT', 'hacked', { a: 1 });
await check('new leaderboard table', false, 'PUT', `leaderboard/hacked/${uuid()}`, daily());
await check('write wotd', false, 'PUT', `wotd/${today}`, { answer: 'x' });
await check('delete wotd', false, 'DELETE', 'wotd');

// Entries.
await check('overwrite a daily score', false, 'PUT', `leaderboard/${today}/${u}`, daily({ score: 1 }));
await check('edit one field', false, 'PUT', `leaderboard/${today}/${u}/score`, 1);
await check('delete a daily score', false, 'DELETE', `leaderboard/${today}/${u}`);
await check('delete a practice entry', false, 'DELETE', `leaderboard/practice/${p}`);
await check('lower a practice level', false, 'PUT', `leaderboard/practice/${p}`, { name: 'A', level: 5 });
await check('rename a practice entry', false, 'PUT', `leaderboard/practice/${p}`, { name: 'B', level: 7 });
await check('old day', false, 'PUT', `leaderboard/${today - 3}/${uuid()}`, daily());
await check('far future day', false, 'PUT', `leaderboard/${today + 2}/${uuid()}`, daily());
await check('key that is not a uuid', false, 'PUT', `leaderboard/${today}/me`, daily());
await check('extra field', false, 'PUT', `leaderboard/${today}/${uuid()}`, daily({ x: 1 }));
await check('missing field', false, 'PUT', `leaderboard/${today}/${uuid()}`, { name: 'A' });
await check('numeric name', false, 'PUT', `leaderboard/${today}/${uuid()}`, daily({ name: 5 }));
await check('huge name', false, 'PUT', `leaderboard/${today}/${uuid()}`, daily({ name: 'a'.repeat(201) }));
await check('text score', false, 'PUT', `leaderboard/${today}/${uuid()}`, daily({ score: '3' }));
await check('negative score', false, 'PUT', `leaderboard/${today}/${uuid()}`, daily({ score: -1 }));
await check('made-up timestamp', false, 'PUT', `leaderboard/${today}/${uuid()}`, daily({ UTC: 1 }));
await check('bad local time', false, 'PUT', `leaderboard/${today}/${uuid()}`, daily({ local: 'x' }));
await check('read whole database', false, 'GET', '');

console.log(failed ? `${failed} failed` : 'all passed');
process.exit(failed ? 1 : 0);
