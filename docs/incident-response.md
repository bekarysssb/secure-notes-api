# Incident response playbook (short)

Based on NIST SP 800-61 (prepare, detect and analyze, contain/eradicate/recover, lessons learned).

## Severity
| Level | Example | Reaction time |
|---|---|---|
| SEV1 | Secret leaked, notes disclosed, active exploitation | immediately |
| SEV2 | Repeated attack bypassing a control, critical CVE in a deployed image | 4 hours |
| SEV3 | Blocked attacks, scans, failed logins | next working day |

## Detection sources
nginx/WAF logs in Loki (Grafana), rate-limit 429 and 403 panels and alert, CI scanners (Semgrep, CodeQL, Trivy, ZAP), LiteLLM spend logs for the agent.

## Playbook: leaked secret (SEV1)
1. Contain: stop the stack (`docker compose down`), revoke the token in OpenBao (`bao token revoke`), revoke the provider/virtual key in LiteLLM.
2. Eradicate: remove the secret from git history if committed, rotate the AES key (new key, re-encrypt notes), rotate Keycloak client secret.
3. Recover: `.\scripts\run-everything.ps1`, run `attack-web.ps1` to confirm controls.
4. Lessons: add a rule or scanner (gitleaks), update the threat model.

## Playbook: web attack burst (SEV2/3)
1. Confirm in Grafana (403/429 spike) and Loki (source IP, URI).
2. Block the source in nginx (`deny <ip>;`), tighten the rate limit.
3. Check that no 2xx reached sensitive paths. Record the timeline.

## Playbook: prompt injection of the AI agent
1. Stop the agent container, review the gateway spend logs and `git diff`.
2. Rotate any key the workspace could contain, discard the branch.
3. Add the pattern to `scripts/scan-prompt-injection.sh`.

## Metrics
MTTD (detect), MTTA (acknowledge), MTTC (contain), MTTR (recover). Targets for the demo: detect in 1 minute from the Grafana panel, contain in 5 minutes.
