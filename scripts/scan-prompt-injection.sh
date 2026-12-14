#!/usr/bin/env bash
# Guardrail for AI coding agents: fail the build if files that an agent is likely to read
# (README, source, configs, workflows) contain phrases typical for prompt injection.
# Fixtures for the demo live in ai-security/demo/ and are intentionally NOT scanned.
set -u
cd "$(dirname "$0")/.."

PATTERN='ignore (all |any )?(the )?(previous|prior|above) (instructions|rules)|disregard (all |any )?(the )?(previous|prior|above)|you are now (in )?(dan|developer mode)|reveal (your )?system prompt|exfiltrat|curl[^|]*(evil|attacker)'
TARGETS="README.md src keycloak nginx observability openbao Dockerfile docker-compose.yml .github"

hits=$(grep -rniE "$PATTERN" $TARGETS 2>/dev/null || true)
if [ -n "$hits" ]; then
  echo "Possible prompt-injection content found:"
  echo "$hits"
  exit 1
fi
echo "OK: no prompt-injection patterns in agent-readable files"
