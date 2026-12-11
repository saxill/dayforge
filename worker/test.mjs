import worker from "./src/index.js";

// A controllable clock: the abuse limits look at time, and the tests should not have to wait.
const realNow = Date.now.bind(Date);
let skew = 0;
Date.now = () => realNow() + skew;
const later = (ms) => { skew += ms; };

const store = new Map();
const env = { DAYFORGE: {
  get: async (k) => store.get(k) ?? null,
  put: async (k, v) => { store.set(k, v); },
  delete: async (k) => { store.delete(k); },
  list: async ({ prefix = "" } = {}) => ({ keys: [...store.keys()].filter((k) => k.startsWith(prefix)).map((name) => ({ name })), list_complete: true }),
}, NVIDIA_NIM_API_KEY: "test-only-nim-key" };
const call = async (method, path, body, token) => {
  const res = await worker.fetch(new Request("https://x.test" + path, {
    method, body: body ? JSON.stringify(body) : undefined,
    headers: token ? { authorization: "Bearer " + token } : {},
  }), env);
  return [res.status, await res.json()];
};
const eq = (label, got, want) => { if (got !== want) { console.error("FAIL", label, got, want); process.exit(1); } console.log("ok  ", label); };
const ok = (label, condition) => { if (!condition) { console.error("FAIL", label); process.exit(1); } console.log("ok  ", label); };

let [s, r] = await call("POST", "/auth/register", { email: "A@b.co", password: "short" }); eq("short password rejected", s, 400);
[s, r] = await call("POST", "/auth/register", { email: "nope", password: "longenough1" }); eq("bad email rejected", s, 400);
[s, r] = await call("POST", "/auth/register", { email: "A@b.co", password: "longenough1", name: "Sam" }); eq("register", s, 201);
const token = r.token;
[s] = await call("POST", "/auth/register", { email: "a@B.co", password: "longenough1" }); eq("duplicate email (case-insensitive)", s, 409);
[s] = await call("POST", "/auth/login", { email: "a@b.co", password: "wrongwrong" }); eq("wrong password", s, 401);
[s] = await call("POST", "/auth/login", { email: "ghost@b.co", password: "longenough1" }); eq("unknown email", s, 401);
[s, r] = await call("POST", "/auth/login", { email: "a@b.co", password: "longenough1" }); eq("login", s, 200); eq("login name", r.user.name, "Sam");
[s] = await call("GET", "/data"); eq("data needs token", s, 401);
[s, r] = await call("GET", "/data", null, token); eq("empty data", r.data, null);
[s, r] = await call("PUT", "/data", { data: { habits: [1, 2] } }, token); eq("put data", s, 200);
[s, r] = await call("GET", "/data", null, token); eq("get data", r.data.habits.length, 2);
[s, r] = await call("GET", "/pair", null, token); eq("empty pair summary has history", r.summary.history.length, 0);
[s] = await call("DELETE", "/account", { email: "someone@else.co" }, token); eq("cannot delete other account", s, 403);
[s, r] = await call("POST", "/auth/register", { email: "b@b.co", password: "longenough2", name: "Alex" }); eq("register second user", s, 201);
const token2 = r.token;
[s, r] = await call("POST", "/pair/invite", {}, token); eq("create pair invite", s, 200);
const inviteCode = r.pair.code;
const pairId = r.pair.id;
ok("invite code is short uppercase", /^[ACDEFGHJKMNPQRTUVWXYZ23479]{6}$/.test(inviteCode));
eq("invite is waiting", r.pair.status, "waiting");
eq("waiting invite has no partner", r.pair.partnerUserId, null);
eq("invite summary belongs to Sam", r.summary.name, "Sam");
[s, r] = await call("GET", "/pair", null, token); eq("get waiting pair", s, 200);
eq("waiting GET has no partner summaries", r.summaries.length, 0);
eq("waiting GET has no nudge", r.latestNudge, null);
[s] = await call("POST", "/pair/join", { code: "BAD" }, token2); eq("invalid invite rejected", s, 400);
[s] = await call("POST", "/pair/join", { code: inviteCode }, token); eq("self invite rejected", s, 400);
[s, r] = await call("POST", "/pair/join", { code: inviteCode }, token2); eq("join pair", s, 200);
eq("joined pair is connected", r.pair.status, "connected");
eq("joined pair partner name", r.pair.partnerName, "Sam");
[s] = await call("POST", "/pair/join", { code: inviteCode }, token); eq("full invite rejected", s, 409);
[s, r] = await call("POST", "/pair/invite", {}, token); eq("connected invite returns current pair", s, 200); eq("connected invite has no join code", r.pair.code, null);
[s, r] = await call("GET", "/pair", null, token); eq("empty partner summary has history", r.summaries[0].history.length, 0);
const history = Array.from({ length: 31 }, (_, index) => ({
  date: `2026-10-${String(index + 1).padStart(2, "0")}`,
  pulse: index,
  habitsDone: index % 5,
  habitsTotal: 5,
  focusMinutes: index,
  focusStreakDays: index,
}));
history.push({
  date: "2026-10-31",
  pulse: 99,
  habitsDone: 4,
  habitsTotal: 4,
  focusMinutes: 1440,
  focusStreakDays: 10000,
  habitName: "Secret habit should not persist",
});
[s, r] = await call("PUT", "/pair/motivation", {
  pulse: 86, habitsDone: 3, habitsTotal: 5, focusMinutes: 42, focusStreakDays: 7, checkedInDate: "2026-10-13",
  history,
}, token); eq("put motivation", s, 200); eq("motivation write acknowledged", r.ok, true);
[s] = await call("PUT", "/pair/motivation", {
  pulse: 86, habitsDone: 3, habitsTotal: 5, focusMinutes: 42, focusStreakDays: 7, checkedInDate: "2026-10-13",
}, token); eq("motivation update without history", s, 200);
[s] = await call("PUT", "/pair/motivation", {
  pulse: 120, habitsDone: 4, habitsTotal: 2, focusMinutes: 10, focusStreakDays: 1, checkedInDate: "2026-10-13",
}, token2); eq("invalid motivation rejected", s, 400);
[s] = await call("PUT", "/pair/motivation", {
  pulse: 72, habitsDone: 2, habitsTotal: 4, focusMinutes: 18, focusStreakDays: 3, checkedInDate: null,
  history: [{ date: "2026-02-30", pulse: 50, habitsDone: 1, habitsTotal: 2, focusMinutes: 10, focusStreakDays: 1 }],
}, token2); eq("invalid history rejected", s, 400);
[s, r] = await call("PUT", "/pair/motivation", {
  pulse: 72, habitsDone: 2, habitsTotal: 4, focusMinutes: 18, focusStreakDays: 3, checkedInDate: null,
  history: [{
    date: "2026-10-12", pulse: 72, habitsDone: 2, habitsTotal: 4, focusMinutes: 18, focusStreakDays: 3,
    habitName: "Private habit name", habitId: "private-id", notes: "private note",
  }],
}, token2); eq("put partner motivation", s, 200);
[s, r] = await call("GET", "/pair", null, token); eq("get connected pair", s, 200);
eq("motivation pulse round trips", r.summary.pulse, 86);
eq("motivation habits round trip", r.summary.habitsDone, 3);
eq("history is capped at 30 entries", r.summary.history.length, 30);
eq("history is sorted oldest first", r.summary.history[0].date, "2026-10-02");
eq("history keeps latest date", r.summary.history[29].date, "2026-10-31");
eq("duplicate date keeps latest entry", r.summary.history[29].pulse, 99);
eq("partner summary is returned", r.summaries.length, 1);
eq("partner motivation round trips", r.summaries[0].focusMinutes, 18);
eq("partner history round trips", r.summaries[0].history[0].date, "2026-10-12");
eq("partner history fields are allowlisted", Object.keys(r.summaries[0].history[0]).sort().join(","), "date,focusMinutes,focusStreakDays,habitsDone,habitsTotal,pulse");
ok("partner summary has no habit-name fields", !JSON.stringify(r.summaries[0]).includes("Private habit name"));
ok("private habit data is not persisted", !String(store.get(`pair:motivation:${pairId}:${r.summaries[0].userId}`)).includes("Private habit name"));
[s, r] = await call("POST", "/pair/nudge", { message: "You have got this!" }, token); eq("send nudge", s, 200); eq("nudge acknowledged", r.ok, true);
[s, r] = await call("GET", "/pair", null, token); eq("sender sees latest nudge", r.latestNudge.message, "You have got this!");
[s, r] = await call("GET", "/pair", null, token2); eq("partner gets nudge", s, 200);
eq("nudge sender name", r.latestNudge.fromName, "Sam");
eq("nudge message", r.latestNudge.message, "You have got this!");
[s] = await call("POST", "/pair/nudge", { message: "Again" }, token); eq("nudge rate limit", s, 429);
[s, r] = await call("POST", "/pair/leave", null, token2); eq("leave pair", s, 200); eq("leave acknowledged", r.ok, true);
ok("pair record cleaned on leave", !store.has(`pair:${pairId}`));
ok("invite record cleaned on leave", !store.has(`pair:invite:${inviteCode}`));
ok("motivation records cleaned on leave", ![...store.keys()].some((key) => key.startsWith(`pair:motivation:${pairId}:`)));
ok("nudge record cleaned on leave", !store.has(`pair:nudge:${pairId}`));
[s, r] = await call("GET", "/pair", null, token); eq("owner is unpaired after leave", r.pair, null); eq("owner has no partner summaries", r.summaries.length, 0);
[s, r] = await call("GET", "/pair", null, token2); eq("partner is unpaired after leave", r.pair, null);
[s, r] = await call("GET", "/data", null, token); eq("cloud data survives pairing", r.data.habits.length, 2);

let nimFetchCalls = 0;
let lastNimRequest;
const originalFetch = globalThis.fetch;
globalThis.fetch = async (input, init) => {
  nimFetchCalls += 1;
  lastNimRequest = { input: String(input), init };
  return new Response(JSON.stringify({
    choices: [{ message: { content: "```json\n{\"summary\":\"A concise article brief.\",\"keyPoints\":[\"The first point.\"]}\n```" } }],
  }), { status: 200, headers: { "content-type": "application/json" } });
};
[s, r] = await call("POST", "/brief", { content: "Article text" }); eq("brief works without an account token", s, 200);
eq("anonymous brief summary returned", r.brief.summary, "A concise article brief.");
[s] = await call("POST", "/brief", {}, token); eq("brief requires article content", s, 400);
[s] = await call("POST", "/brief", { content: "x".repeat(20_001) }, token); eq("brief content is capped", s, 413);
[s, r] = await call("POST", "/brief", { content: "Article text", title: "A story" }, token); eq("brief request", s, 200);
eq("brief summary returned", r.brief.summary, "A concise article brief.");
eq("brief key point returned", r.brief.keyPoints[0], "The first point.");
eq("brief uses default NIM endpoint", lastNimRequest.input, "https://integrate.api.nvidia.com/v1/chat/completions");
const nimPayload = JSON.parse(lastNimRequest.init.body);
eq("brief uses a fast instruct model first", nimPayload.model, "google/gemma-4-31b-it");
eq("brief leaves room for the answer", nimPayload.max_tokens >= 600, true);
eq("brief sends bearer auth upstream", lastNimRequest.init.headers.authorization, "Bearer test-only-nim-key");
eq("brief request includes article", nimPayload.messages[1].content.includes("Article text"), true);
[s, r] = await call("POST", "/brief", { content: "Another article" }, token); eq("brief rate limit", s, 429);
eq("rate limited brief does not call NIM", nimFetchCalls, 2);
[s, r] = await call("POST", "/brief", { content: "Article text", title: "A story" }, token); eq("cached brief skips the rate limit", s, 200);
eq("cached brief does not call NIM", nimFetchCalls, 2);
eq("cached brief summary returned", r.brief.summary, "A concise article brief.");

nimFetchCalls = 0;
let nimModelsTried = [];
globalThis.fetch = async (input, init) => {
  nimFetchCalls += 1;
  const model = JSON.parse(init.body).model;
  nimModelsTried.push(model);
  if (nimFetchCalls === 1) return new Response("model busy", { status: 503 });
  return new Response(JSON.stringify({
    choices: [{ message: { content: "<think>Let me read it.</think>{\"summary\":\"Backup model brief.\",\"keyPoints\":[]}" } }],
  }), { status: 200 });
};
[s, r] = await call("POST", "/brief", { content: "Fallback article" }, token2); eq("brief falls back to the next model", s, 200);
eq("fallback brief summary returned", r.brief.summary, "Backup model brief.");
eq("fallback tried the second model", nimModelsTried[1], "nv-mistralai/mistral-nemo-12b-instruct");
// Every model call takes the client's turn, even a failed one, so each phase starts ten seconds later.
const nextBrief = () => { later(11_000); for (const key of [...store.keys()]) if (key.startsWith("brief:rate:")) store.delete(key); };
nextBrief();

globalThis.fetch = async () => new Response("upstream unavailable", { status: 503 });
[s, r] = await call("POST", "/brief", { content: "Outage article" }, token2); eq("NIM outage is surfaced", s, 503);
eq("NIM outage has clear error", r.error, "The AI brief service is busy. Please try again in a minute.");
globalThis.fetch = async () => new Response(JSON.stringify({ choices: [{ message: { content: "not JSON" } }] }), { status: 200 });
nextBrief();
[s, r] = await call("POST", "/brief", { content: "Unusable article" }, token2); eq("unusable NIM output is surfaced", s, 502);
eq("unusable output has clear error", r.error, "The AI brief service returned unusable output.");
delete env.NVIDIA_NIM_API_KEY;
nextBrief();
[s, r] = await call("POST", "/brief", { content: "Keyless article" }, token2); eq("missing NIM key is surfaced", s, 503);
eq("missing NIM key has clear error", r.error, "The AI brief service is not configured.");
env.NVIDIA_NIM_API_KEY = "test-only-nim-key";

const aiModelsTried = [];
nimFetchCalls = 0;
globalThis.fetch = async () => { nimFetchCalls += 1; return new Response("unused", { status: 500 }); };
env.AI = { run: async (model) => {
  aiModelsTried.push(model);
  if (aiModelsTried.length === 1) throw new Error("capacity");
  return { response: "{\"summary\":\"Edge brief.\",\"keyPoints\":[\"One.\"]}" };
} };
nextBrief();
[s, r] = await call("POST", "/brief", { content: "Edge article" }, token2); eq("Workers AI brief", s, 200);
eq("Workers AI brief summary", r.brief.summary, "Edge brief.");
eq("Workers AI is tried first", aiModelsTried[0], "@cf/meta/llama-3.3-70b-instruct-fp8-fast");
eq("Workers AI falls back to its next model", aiModelsTried.length, 2);
eq("NIM is not called when Workers AI answers", nimFetchCalls, 0);
delete env.AI;

// ---- abuse limits
const slowNim = async () => {
  nimFetchCalls += 1;
  await new Promise((resolve) => setTimeout(resolve, 20));
  return new Response(JSON.stringify({ choices: [{ message: { content: "{\"summary\":\"Ok.\",\"keyPoints\":[]}" } }] }), { status: 200 });
};
const briefAs = (content, tok, title) => call("POST", "/brief", { content, ...(title ? { title } : {}) }, tok);
globalThis.fetch = slowNim;
nimFetchCalls = 0;
nextBrief();
const burst = await Promise.all([1, 2, 3, 4, 5, 6].map((n) => briefAs(`Parallel article ${n}`, token2)));
eq("parallel briefs: one model call", nimFetchCalls, 1);
eq("parallel briefs: one succeeds", burst.filter(([status]) => status === 200).length, 1);
eq("parallel briefs: the rest are limited", burst.filter(([status]) => status === 429).length, 5);

globalThis.fetch = async () => { nimFetchCalls += 1; return new Response("down", { status: 503 }); };
nimFetchCalls = 0;
nextBrief();
[s] = await briefAs("Failing article one", token2); eq("failing brief is a 503", s, 503);
const callsAfterFailure = nimFetchCalls;
[s] = await briefAs("Failing article two", token2); eq("a failed brief still uses the client's turn", s, 429);
eq("the limited retry makes no model call", nimFetchCalls, callsAfterFailure);

globalThis.fetch = slowNim;
nimFetchCalls = 0;
nextBrief();
await briefAs("CC dddddd", token2, "AA\nBB");
nextBrief();
await briefAs("BB\nCC dddddd", token2, "AA");
eq("title and content cannot share a cache entry", nimFetchCalls, 2);

const anonymous = [];
for (let n = 0; n < 22; n++) {
  nextBrief();
  const res = await worker.fetch(new Request("https://x.test/brief", {
    method: "POST", body: JSON.stringify({ content: `Anonymous article ${n}` }), headers: { "cf-connecting-ip": "203.0.113.9" },
  }), env);
  anonymous.push(res.status);
}
eq("signed-out readers get 20 briefs an hour", anonymous.filter((status) => status === 200).length, 20);
eq("the 21st signed-out brief is refused", anonymous[20], 429);
globalThis.fetch = originalFetch;

[s] = await call("POST", "/auth/login", { email: "x@b.co", password: "p".repeat(70_000) }); eq("oversized small-route body is refused", s, 413);
const endless = new ReadableStream({ pull(controller) { controller.enqueue(new TextEncoder().encode("x".repeat(40_000))); } });
const endlessRes = await worker.fetch(new Request("https://x.test/auth/login", { method: "POST", body: endless, duplex: "half" }), env);
eq("a body with no length is cut off while reading", endlessRes.status, 413);

const loginTries = [];
for (let n = 0; n < 10; n++) loginTries.push((await call("POST", "/auth/login", { email: "lock@b.co", password: "wrongwrong" }))[0]);
eq("eight sign-in tries are answered", loginTries.slice(0, 8).every((status) => status === 401), true);
eq("the ninth sign-in try is throttled", loginTries[8], 429);
[s] = await call("POST", "/auth/login", { email: "a@b.co", password: "longenough1" }); eq("other accounts can still sign in", s, 200);
[s] = await call("POST", "/auth/login", { email: "e".repeat(60_000) + "@b.co", password: "wrongwrong" }); eq("an overlong email is refused before any limiter", s, 400);
ok("no stored key is longer than KV allows", [...store.keys()].every((key) => key.length <= 512));

[s, r] = await call("POST", "/auth/register", { email: "c@b.co", password: "longenough3", name: "Cam" }); const token3 = r.token;
const guesses = [];
for (let n = 0; n < 12; n++) guesses.push((await call("POST", "/pair/join", { code: "ACDEFG" }, token3))[0]);
eq("ten wrong invite codes are answered", guesses.slice(0, 10).every((status) => status === 404), true);
eq("the eleventh invite guess is throttled", guesses[10], 429);

// ---- sessions
[s, r] = await call("GET", "/pair", null, token); const samId = r.summary.userId;
ok("no stored key contains a raw session token", ![...store.keys()].some((key) => key.includes(token)));
ok("sessions live under hashed keys", [...store.keys()].some((key) => key.startsWith("sess:h:")));
[s] = await call("GET", "/data", null, "short"); eq("malformed token is rejected", s, 401);
store.set("sess:legacylegacylegacylegacy1234", samId);
[s] = await call("GET", "/data", null, "legacylegacylegacylegacy1234"); eq("sessions from before hashing still work", s, 200);

// ---- joining and nudging at the same moment
[s, r] = await call("POST", "/auth/register", { email: "o@b.co", password: "longenough1", name: "Owen" }); const tokenO = r.token;
[s, r] = await call("POST", "/auth/register", { email: "x@b.co", password: "longenough1", name: "Xia" }); const tokenX = r.token;
[s, r] = await call("POST", "/auth/register", { email: "y@b.co", password: "longenough1", name: "Yan" }); const tokenY = r.token;
[s, r] = await call("POST", "/pair/invite", {}, tokenO); const raceCode = r.pair.code;
const raced = await Promise.all([call("POST", "/pair/join", { code: raceCode }, tokenX), call("POST", "/pair/join", { code: raceCode }, tokenY)]);
eq("two joins at once: one wins", raced.filter(([status]) => status === 200).length, 1);
eq("two joins at once: the other is told the pair is full", raced.filter(([status]) => status === 409).length, 1);
const winner = raced[0][0] === 200 ? tokenX : tokenY;
const loser = winner === tokenX ? tokenY : tokenX;
[s, r] = await call("GET", "/pair", null, winner); eq("the winner is connected", r.pair.status, "connected");
[s, r] = await call("GET", "/pair", null, loser); eq("the loser is not paired", r.pair, null);
const nudges = await Promise.all([1, 2, 3, 4, 5].map(() => call("POST", "/pair/nudge", { message: "go" }, tokenO)));
eq("parallel nudges: one goes through", nudges.filter(([status]) => status === 200).length, 1);
eq("parallel nudges: the rest wait a minute", nudges.filter(([status]) => status === 429).length, 4);

// ---- deleting an account
[s, r] = await call("POST", "/auth/register", { email: "fresh@b.co", password: "longenough1", name: "Fay" });
[s] = await call("DELETE", "/account", { email: "fresh@b.co" }, r.token); eq("a session that just signed in can delete", s, 200);
[s, r] = await call("GET", "/pair", null, tokenO); const ownerId = r.summary.userId;
[s, r] = await call("POST", "/auth/login", { email: "o@b.co", password: "longenough1" }); const tokenO2 = r.token;
await call("PUT", "/data", { data: { note: 1 } }, tokenO);
later(11 * 60_000);
[s] = await call("DELETE", "/account", { email: "o@b.co" }, tokenO); eq("an older session needs the password to delete", s, 403);
[s] = await call("DELETE", "/account", { email: "o@b.co", password: "not-the-password" }, tokenO); eq("a wrong password cannot delete", s, 403);
ok("nothing was deleted by the refused tries", store.has(`data:${ownerId}`));
[s] = await call("DELETE", "/account", { email: "o@b.co", password: "longenough1" }, tokenO); eq("the password deletes the account", s, 200);
[s] = await call("GET", "/data", null, tokenO2); eq("the account's other session is dead too", s, 401);
[s] = await call("PUT", "/data", { data: { x: 1 } }, tokenO2); eq("a deleted account cannot write data", s, 401);
[s] = await call("POST", "/pair/nudge", { message: "ghost" }, tokenO2); eq("a deleted account cannot nudge", s, 401);
[s] = await call("POST", "/auth/login", { email: "o@b.co", password: "longenough1" }); eq("a deleted account cannot sign in", s, 401);
[s, r] = await call("GET", "/pair", null, winner); eq("the partner is unpaired when the owner deletes", r.pair, null); eq("no partner summary is left behind", r.summaries.length, 0);
ok("no records of the deleted account remain", ![...store.keys()].some((key) => key.includes(ownerId) && !key.startsWith("deleted:") && !key.startsWith("rl:")));

// A deletion that fails partway can be finished by a retry.
[s, r] = await call("POST", "/auth/register", { email: "retry@b.co", password: "longenough1", name: "Rae" }); const tokenR = r.token;
[s, r] = await call("GET", "/pair", null, tokenR); const retryId = r.summary.userId;
await call("PUT", "/data", { data: { diary: 1 } }, tokenR);
const realDelete = env.DAYFORGE.delete;
env.DAYFORGE.delete = async (key) => { if (key.startsWith("user:profile:")) throw new Error("KV down"); return realDelete(key); };
[s] = await call("DELETE", "/account", { email: "retry@b.co" }, tokenR); eq("a deletion that fails partway reports an error", s, 500);
env.DAYFORGE.delete = realDelete;
ok("the account record survives a failed deletion", store.has("user:retry@b.co"));
[s] = await call("GET", "/data", null, tokenR); eq("a half-deleted account's session is already dead", s, 401);
[s] = await call("DELETE", "/account", { email: "retry@b.co" }, tokenR); eq("a retry needs the password", s, 403);
[s] = await call("DELETE", "/account", { email: "retry@b.co", password: "longenough1" }, tokenR); eq("the retried deletion completes", s, 200);
ok("a retried deletion leaves nothing behind", ![...store.keys()].some((key) => key.includes(retryId) && !key.startsWith("deleted:") && !key.startsWith("rl:")) && !store.has("user:retry@b.co"));
[s] = await call("POST", "/auth/login", { email: "retry@b.co", password: "longenough1" }); eq("the finished deletion cannot sign in", s, 401);

// History only grows: a save that lost days cannot wipe the cloud copy, and deleting the account removes it all.
[s, r] = await call("POST", "/auth/register", { email: "hist@b.co", password: "longenough1", name: "Hal" }); const tokenH = r.token;
[s, r] = await call("GET", "/pair", null, tokenH); const histId = r.summary.userId;
await call("PUT", "/data", { data: { habitLog: { "2026-01-01|run": 3 }, brainLog: { "2026-01-01": 5 }, drillBests: { a: 9 }, drillRounds: 4 } }, tokenH);
later(2000);
await call("PUT", "/data", { data: { habitLog: { "2026-01-02|run": 1 }, brainLog: {}, drillBests: { a: 2 }, drillRounds: 1 } }, tokenH);
[s, r] = await call("GET", "/data", null, tokenH);
eq("history from an earlier save survives a save that lost it", r.data.habitLog["2026-01-01|run"], 3);
eq("a new day is added to the history", r.data.habitLog["2026-01-02|run"], 1);
eq("brain history is kept too", r.data.brainLog["2026-01-01"], 5);
eq("a personal best only goes up", r.data.drillBests.a, 9);
eq("the round count only goes up", r.data.drillRounds, 4);
ok("a daily snapshot of the previous copy is kept", [...store.keys()].some((key) => key.startsWith(`snap:${histId}:`)));
const hugeLog = {};
for (let n = 0; n < 60_000; n++) hugeLog[`2026-01-01|habit-number-${n}-with-a-long-name`] = 1;
[s] = await call("PUT", "/data", { data: { habitLog: hugeLog } }, tokenH); eq("a history too large to store is refused", s, 413);
[s] = await call("DELETE", "/account", { email: "hist@b.co" }, tokenH); eq("a fresh session deletes the account with history", s, 200);
ok("history, brain history and snapshots are deleted too", ![...store.keys()].some((key) => key.includes(histId) && !key.startsWith("deleted:") && !key.startsWith("rl:")));

[s] = await call("POST", "/auth/logout", null, token); eq("logout", s, 200);
[s] = await call("GET", "/data", null, token); eq("token dead after logout", s, 401);
console.log("all passed");
