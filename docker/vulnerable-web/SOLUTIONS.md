# vulnerable-web — Walkthrough & Fixes

## 1. SQL injection login bypass
Exploit:
```
curl -X POST http://<host>:5000/login \
  -d "username=admin' -- " -d "password=anything"
```
The trailing comment marker skips the password check. Response includes the flag.

Fix: use parameterized queries —
`cur.execute("SELECT * FROM users WHERE username=? AND password=?", (username, password))`

## 2. Hardcoded secrets
`SECRET_KEY` and `DB_PASSWORD` are baked into the image, visible via
`docker history`, image layer inspection, or source review.

Fix: inject via Kubernetes Secret + env var (or better, an external secret
manager), never bake into source/image layers.

## 3. Debug endpoint leaking environment
```
curl http://<host>:5000/debug
```
Returns every env var, including anything injected by Kubernetes. Flag included.

Fix: remove debug/introspection endpoints entirely before shipping, or gate
behind auth + internal-only network policy.

## 4. Flask debug mode
With debug mode on, an unhandled exception can expose the interactive
debugger, which allows arbitrary code execution if reachable.

Fix: disable debug mode in any non-local environment, always.
