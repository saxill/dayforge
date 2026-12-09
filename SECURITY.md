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
- CORS is open (`*`) and stored data does not expire.
