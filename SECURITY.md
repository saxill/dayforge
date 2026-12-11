# Security policy

Please do not report credentials, session tokens, private user data, or production payloads in a public issue.

For a private report, contact the repository owner through GitHub.

## What the Worker already limits

- Sign-in tries, sign-ups, invite-code guesses, nudges and AI briefs are rate limited. Workers KV has no atomic counters, so these limits are best effort: they stop parallel bursts and slow everything else. For a hard guarantee, add a Cloudflare rate-limiting rule in front of the Worker.
- Session tokens are stored hashed. Deleting an account needs the password (or a sign-in from the last ten minutes), revokes every session, and removes the account's pairing data.
- Request bodies are capped while they are read: 64 KB for most routes, 128 KB for briefs, 5 MB for synced data.

## Known gaps

- There is no email verification, so someone can register an address they do not own, and the sign-up response says when an address is taken.
- Two people joining one invite at the same moment is narrowed but not fully closed. KV cannot compare and set; a Durable Object would.
- Two limits are shared by everyone, so a determined person with several accounts or IPs can use them up and switch the feature off for a while: 600 wrong invite codes an hour (pairing) and 1000 signed-out AI briefs a day. They exist to cap brute-forcing of the 6-character invite code and the AI bill. Longer invite codes would let the first one go, but both apps hard-code six characters, so that needs an app update first.
- `GET /news` and `GET /article` need no account and have no per-caller limit. `/news?refresh=1` re-reads the feeds and asks the AI at most once a minute for everyone, and `/article` only fetches a short list of news sites. `/news` also returns the last AI error text.
- Synced data keeps a snapshot of the previous save for each day, for 30 days, and the habit and brain-training histories only grow (each capped at 2 MB). All of it is deleted with the account.
- CORS is open (`*`) and stored data does not expire.
