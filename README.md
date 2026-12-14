# SecureNotes API

A small service for confidential notes, built as a secure-development reference project (SSSD course).
Kotlin + Ktor API, Keycloak (OAuth2/OIDC), AES-256-GCM encryption, OpenBao for secrets,
nginx + ModSecurity WAF at the edge, Prometheus / Loki / Grafana monitoring, GitHub Actions security gates.

## Run everything (Windows PowerShell, Docker Desktop must be running)
```powershell
.\scripts\run-everything.ps1
```
It creates `.env` with random values, starts all services, waits until they are healthy and creates demo traffic.

| What | URL |
|------|-----|
| API (TLS + WAF) | https://localhost:8443/ |
| Grafana | http://localhost:3000 (admin / `GRAFANA_ADMIN_PASSWORD` in `.env`) |
| OpenBao UI | http://localhost:8200 (token = `BAO_ROOT_TOKEN` in `.env`) |
| Keycloak | http://localhost:8080 (admin / `KC_ADMIN_PASSWORD` in `.env`) |

Demo users (realm import, demo credentials only): `demo` / `demo-password-change-me`, `mallory` / `mallory-password-change-me`.

## API
- `POST /notes` create an encrypted note (JWT required)
- `GET /notes/{id}` read one note, owner only
- `GET /notes` list own notes

## Security overview
- Authentication: Keycloak JWT (RS256, issuer and client check). Authorization: owner check on every note.
- Encryption: AES-256-GCM, random IV per note. The key is generated into OpenBao and fetched by the API at startup.
- Edge: TLS, security headers, rate limit (429), body limit, ModSecurity WAF.
- Runtime: distroless non-root containers, read-only FS, `cap_drop: ALL`, internal network.
- Pipeline (`.github/workflows/ci.yml`): build, SAST (Semgrep, CodeQL), SCA (Trivy), DAST (OWASP ZAP), AI guardrail scan.
- AI agent safety: `CLAUDE.md`, `.claude/settings.json`, `ai-security/`.

## Documentation
- [Registry of apps and policies](docs/app-registry.md)
- [Threat model with risk scores](docs/threat-model.md)
- [Developer's guide and delivery process](docs/developer-guide.md)
- [AI security](docs/ai-security.md)
- [Runtime security](docs/runtime-security.md)
- [Demo script](docs/demo-script.md)

## Showcases
- Web attacks: `.\scripts\attack-web.ps1`
- Attacking the coding AI agent: [ai-security/ATTACK-DEMO.md](ai-security/ATTACK-DEMO.md)

## Known limits
OpenBao runs in dev mode (in-memory), notes are stored in memory, Keycloak runs in `start-dev`,
the ZAP scan is a baseline scan without authentication. See the threat model for accepted risks.
