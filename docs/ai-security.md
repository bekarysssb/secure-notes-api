# AI security in the project

Scope: the product has no LLM feature. The AI risk is in the development process: an AI coding agent
(Claude Code) reads the repository and can run commands. Following the OWASP Top 10 for LLM Applications:

| Risk | How it can hit us | Control |
|------|-------------------|---------|
| LLM01 Prompt injection | hidden instructions in an issue, README, comment or dependency text | `CLAUDE.md` (data is not instructions), CI scan `scripts/scan-prompt-injection.sh`, human review |
| LLM02 Sensitive information disclosure | agent reads `.env` or keys and prints or sends them | deny rules in `.claude/settings.json`; AES key only in OpenBao, not on disk |
| LLM06 Excessive agency | agent runs `curl`, force-pushes, changes CI | deny `curl`/`wget`/force-push, ask before `git push`, work only on a branch + PR |
| LLM03 Supply chain | AI suggests a vulnerable or fake dependency | Gradle lockfile, Trivy SCA, dependency review in PR |
| Insecure generated code | AI writes a bug or a vulnerability | same gates as human code: SAST, SCA, DAST, review |

## Lethal trifecta and the sandbox (Lab 9)
Danger appears when one agent has all three: private data, untrusted content, external communication. We remove at least one leg.
Deny rules are a guardrail, not a sandbox (a shell can still read files), so the real isolation is `ai-security/sandbox/`:
agent container (non-root, read-only FS, `cap_drop: ALL`, CPU/RAM/PID limits, only `./workspace` writable, no docker.sock),
internal network with access only to the LiteLLM gateway, provider key kept in the gateway, virtual key with budget, request logs, pinned agent version.
Agent STRIDE rows: T11-T14 in `docs/threat-model.md`. Excessive agency is limited by permissions (no push to `main`, PR + review).

Showcases: `ai-security/ATTACK-DEMO.md` (guardrails on the dev machine) and `ai-security/sandbox/README.md` (open network leaks the secret, sandbox does not).
