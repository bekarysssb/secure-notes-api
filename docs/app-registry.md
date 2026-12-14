# Registry of applications and critical policies

## Legend
SecureNotes is a small service for a legal-tech team: lawyers store confidential client notes.
Requirements: only the owner can read a note, notes are encrypted at rest, every request is auditable,
and the whole platform starts with one command.

## Registry
| # | Application | Purpose | Version | Data class | Exposure | Access control |
|---|-------------|---------|---------|------------|----------|----------------|
| 1 | SecureNotes API | Notes REST API (Kotlin/Ktor) | built in CI | Confidential (client notes) | internal network only | JWT from Keycloak, owner check |
| 2 | Keycloak | Identity provider, OAuth2/OIDC | 26.8.1 | Restricted (accounts) | 127.0.0.1:8080 | admin password from `.env`, brute-force protection |
| 3 | nginx (unprivileged) | TLS reverse proxy, rate limit | 1.27-alpine | Public edge | 127.0.0.1:8443 (HTTPS) | TLS 1.2/1.3 only |
| 4 | ModSecurity WAF | OWASP CRS filtering | modsecurity-crs:nginx | Internal | internal network only | - |
| 5 | OpenBao | Secrets manager (AES key) | 2.6.2 (dev mode) | Secret | 127.0.0.1:8200 | token with policy `secure-notes-read` |
| 6 | Prometheus + exporters | Metrics | 2.53.0 | Internal | internal network only | - |
| 7 | Loki + Promtail | Log storage and shipping | 3.0.0 | Internal (access logs) | internal network only | - |
| 8 | Grafana | Dashboards | 11.1.0 | Internal | 127.0.0.1:3000 | admin password from `.env` |
| 9 | GitHub Actions | CI/CD security gates | - | Source code | GitHub | PR + checks (branch protection on `main`) |
| 10 | LiteLLM gateway + agent sandbox | AI gateway and isolated coding agent (Lab 9) | main-stable | Internal (prompts, keys) | 127.0.0.1:4000 | master key + virtual keys with budget |

## Common policies and standards (only the most critical)
| Policy | Rule in this project | Standard it follows |
|--------|----------------------|---------------------|
| P1 No secrets in git | `.env`, keys, certs are git-ignored; the AES key exists only in OpenBao | NIST SSDF (SP 800-218) PS.1; OWASP Top 10 A02 |
| P2 Authenticate and authorize every request | OIDC JWT (RS256, issuer + client check) and owner check on every note | OWASP ASVS 4.0 (V2, V4); OWASP Top 10 A01 |
| P3 Protect data | AES-256-GCM with random 96-bit IV; TLS 1.2+ | OWASP ASVS V6, V9 |
| P4 Least privilege runtime | API and edge proxy: non-root, read-only FS, `cap_drop: ALL`; all services: internal network, memory limits (other services are not yet fully hardened, see Known limits) | CIS Docker Benchmark (selected controls) |
| P5 Nothing reaches `main` unchecked | PR + build, SAST, SCA, DAST, AI guardrail scan + review | NIST SSDF PW.7, PW.8 |
| P6 AI agents are untrusted-input readers | deny rules, no secrets on disk, human review | OWASP Top 10 for LLM Applications (LLM01, LLM02, LLM06) |

## Inventory details (security view)
| Application | Owner | Business criticality | Security criticality | Hosting | Depends on | Auth | Recovery | Known risks |
|---|---|---|---|---|---|---|---|---|
| SecureNotes API | Sharipbay Bekarys (developer) | High | Critical (client data) | Docker Compose (local / VM) | Keycloak, OpenBao | JWT (OIDC) | rebuild image, notes are in memory (RPO = restart) | in-memory storage |
| Keycloak | Bekarys | High | Critical | container, `start-dev` | own H2 DB | admin password | re-import realm JSON | dev mode, demo users in realm |
| nginx + WAF | Bekarys | High | High | container | API, Keycloak | TLS | restart | self-signed cert |
| OpenBao | Bekarys | High | Critical | container, dev mode | - | token + policy | `openbao-init` recreates key | key lost on restart (demo), root token in `.env` |
| Observability stack | Bekarys | Medium | Medium | containers | nginx, node | admin password | recreate from provisioning | docker.sock mounted into Promtail |
| LiteLLM + agent sandbox | Bekarys | Medium | High | containers | provider API, Postgres | virtual keys | recreate | provider key lives in the gateway |

Owner is a single person because the project is solo. Roles (RACI): developer, security reviewer (self-review, limitation), operator.

## Policy documents (policy / standard / procedure)
- Policy (what and why): P1-P6 above.
- Standard (mandatory how): TLS 1.2+, AES-256-GCM, JWT RS256, no `latest` tags, secrets only in OpenBao.
- Procedure (steps): `docs/developer-guide.md` (delivery), `docs/incident-response.md` (incidents).
- Guideline (advice): `CLAUDE.md` for AI agents, `docs/demo-script.md`.
