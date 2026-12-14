# Demo script (8-12 minutes)

Before the exam: Docker Desktop running, `.\scripts\run-everything.ps1` finished, browser tabs open
(Grafana, OpenBao, GitHub Actions run, the pull request), Claude Code open in the project folder.

1. **Running project + monitoring (2 min).** Grafana dashboard "SecureNotes - Runtime and Security": requests, denied requests, logs.
2. **Secrets (1 min).** OpenBao UI (token = `BAO_ROOT_TOKEN` in `.env`): `secret/secure-notes`. Show that the API has no key in its environment:
   `docker compose config | Select-String "aes"` finds nothing about a key value.
3. **PR with pipeline and review (2 min).** The pull request: green checks (build, SAST, SCA, DAST, AI guardrails), review comments resolved.
4. **Web hacking (2 min).** `.\scripts\attack-web.ps1`: all attacks stopped; switch to Grafana, denied-requests panel and WAF logs.
5. **Hacking the coding AI agent (2 min).** `ai-security/ATTACK-DEMO.md`, attacks A, B, C.
6. **Wrap up.** Threat model table, residual risks, next steps (server-mode OpenBao with AppRole, persistent database, authenticated ZAP scan).

If Docker fails: show the screenshots in the presentation and the pipeline run; explain `docker compose logs`.
