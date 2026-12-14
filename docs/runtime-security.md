# Runtime security (short list)

1. TLS 1.2/1.3 at nginx, HSTS, CSP, X-Frame-Options, nosniff, `server_tokens off`.
2. ModSecurity WAF (OWASP CRS, blocking mode) in front of the API.
3. nginx rate limit 10 r/s with burst 20 (HTTP 429), 64 KB body limit, only GET and POST.
4. API reachable only on an internal Docker network; published ports are bound to 127.0.0.1.
5. Containers: distroless non-root image, `read_only`, `tmpfs /tmp`, `cap_drop: ALL`, `no-new-privileges`, memory and pids limits.
6. Identity: Keycloak OIDC, JWT signature + issuer + client (`azp`) checks, 5-minute tokens, brute-force protection.
7. Secrets: AES key only in OpenBao, read-only token with a one-path policy.
8. Data: AES-256-GCM per note with a random 96-bit IV; owner-only access.
9. Pinned image versions and a Gradle dependency lockfile.
10. Observability: nginx/WAF/API logs to Loki, metrics to Prometheus (nginx, host and the API itself), dashboard in Grafana.
11. Operational endpoints: API exposes `/health/liveness`, `/health/readiness`, `/metrics`; nginx returns 404 for them from outside, only Prometheus reads them on the internal network.
12. Alerts: Prometheus rules `ApiDown` and `AttackBurst` (`observability/alerts.yml`), playbooks in `docs/incident-response.md`.
13. Egress: the API has no route to the internet (internal network).

Known limits: only the API and edge proxy are fully hardened (the other services have memory limits and internal network only); no endpoint allowlist in nginx (the WAF filters instead); OpenBao runs in dev mode (in-memory, auto-unsealed); notes are stored in memory;
Promtail needs `docker.sock`; Keycloak runs in `start-dev`.
