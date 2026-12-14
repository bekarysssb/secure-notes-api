# Threat model and risk scores

Method: STRIDE per component, scored with Likelihood (L) x Impact (I), both 1-5 (expert judgment of the team).
Risk = L x I. Levels: 1-4 Low, 5-9 Medium, 10-14 High, 15-25 Critical.
Residual = score after the listed mitigations.

| ID | Threat (STRIDE) | L | I | Risk | Mitigation | Residual |
|----|-----------------|---|---|------|------------|----------|
| T1 | Spoofing: forged or stolen JWT | 3 | 5 | **15 Critical** | RS256 keys from Keycloak JWKS, issuer + `azp` check, 5-minute tokens, TLS | 1x5 = 5 Medium |
| T2 | Info disclosure: IDOR, reading another user's note | 4 | 5 | **20 Critical** | owner check by token `sub`, random UUID ids | 1x5 = 5 Medium |
| T3 | Tampering: SQLi / XSS / path traversal | 4 | 4 | **16 Critical** | ModSecurity CRS, JSON-only API, CSP, no SQL or HTML rendering | 2x3 = 6 Medium |
| T4 | Info disclosure: leaked secrets (repo, env, AI agent) | 3 | 5 | **15 Critical** | OpenBao, git-ignore, agent deny rules, read-only scoped token | 2x4 = 8 Medium |
| T5 | Info disclosure: notes at rest / memory dump | 2 | 5 | 10 High | AES-256-GCM, key outside the container filesystem | 1x5 = 5 Medium |
| T6 | DoS: flood or brute force | 4 | 3 | 12 High | rate limit 10 r/s (429), 64 KB body limit, Keycloak brute-force protection, memory and pids limits | 2x3 = 6 Medium |
| T7 | Supply chain: vulnerable dependency or image | 4 | 4 | **16 Critical** | Trivy SCA, Gradle lockfile, pinned image tags, CodeQL + Semgrep | 2x4 = 8 Medium |
| T8 | Elevation: container breakout, lateral movement | 2 | 5 | 10 High | distroless non-root, read-only FS, `cap_drop: ALL`, internal network | 1x5 = 5 Medium |
| T9 | Tampering/EoP: prompt injection of the coding AI agent | 4 | 4 | **16 Critical** | `CLAUDE.md` rules, deny rules, no secrets on disk, PR + CI gates + human review, injection scan | 2x4 = 8 Medium |
| T10 | Repudiation: no audit trail | 3 | 3 | 9 Medium | nginx/WAF logs to Loki, Grafana panels | 1x3 = 3 Low |

Result: 5 critical and 2 high risks before mitigation; no risk above Medium (8) after mitigation.
Accepted risks: dev-mode OpenBao (in-memory, root token in `.env`), in-memory notes storage, demo credentials in the realm import.

Scores are in `docs/threat-model.md` and drive the slide "Risk model with scores".

## Method: PASTA mapped to this project
| PASTA stage | What we did |
|---|---|
| 1 Objectives | Confidential client notes; only the owner reads; auditable; one-command start |
| 2 Technical scope | Components in `docs/app-registry.md`, data flow below |
| 3 Decomposition | DFD with trust boundaries below |
| 4 Threat analysis | Actors and STRIDE below; threat libraries: OWASP Top 10, OWASP Top 10 for LLM Apps, CAPEC-style attack patterns |
| 5 Vulnerabilities | SAST (Semgrep, CodeQL), SCA (Trivy), DAST (ZAP baseline), manual attacks in `scripts/attack-web.ps1` |
| 6 Attack modelling | Attack scripts: stolen token, IDOR, SQLi, XSS, traversal, oversize body, wrong method, flood; AI agent attacks A/B/C and sandbox exfiltration |
| 7 Risk and impact | Score table above (L x I), residual after mitigation |

## Actors and assets
| Actors | Assets |
|---|---|
| Lawyer (legit user) | Client notes (Confidential) |
| Another lawyer (malicious insider, IDOR) | AES key in OpenBao |
| Anonymous internet attacker | JWT signing keys (Keycloak), user accounts |
| Compromised dependency / image (supply chain) | Source code and CI secrets |
| Poisoned content that the AI agent reads | Developer machine, `.env`, provider API key |

## Data flow diagram with trust boundaries
```mermaid
flowchart LR
  U[User / attacker] -->|HTTPS 8443| N
  subgraph DMZ [Trust boundary: edge]
    N[nginx + rate limit] --> W[ModSecurity WAF]
  end
  subgraph INT [Trust boundary: internal network]
    W --> A[SecureNotes API]
    A -->|JWKS / token check| K[Keycloak]
    A -->|read AES key, scoped token| B[OpenBao]
    N -.logs.-> L[Promtail / Loki]
    N -.metrics.-> P[Prometheus] --> G[Grafana]
  end
  subgraph DEV [Trust boundary: developer + CI]
    D[Developer + AI agent sandbox] -->|PR| C[GitHub Actions gates]
  end
  C -->|image| A
```

## Extra STRIDE rows: AI coding agent
| ID | Threat | L | I | Risk | Mitigation |
|---|---|---|---|---|---|
| T11 | Excessive agency: agent runs shell, deletes or pushes | 3 | 5 | 15 Critical | sandbox container (non-root, read-only FS, no host creds), deny rules, no push to `main` |
| T12 | Data exfiltration via lethal trifecta (secret + untrusted content + network) | 3 | 5 | 15 Critical | agent on internal network, no secrets in workspace, egress only through the AI gateway |
| T13 | Provider key theft / cost abuse | 3 | 4 | 12 High | key only in gateway, virtual key with budget, request logs |
| T14 | Repudiation: no trace of what the agent did | 3 | 3 | 9 Medium | gateway spend logs with prompts, Git history, PR review |
