# PETE MCP Gateway

[![checks](https://github.com/Aim67TQ7/pete-mcp/actions/workflows/ci.yml/badge.svg)](https://github.com/Aim67TQ7/pete-mcp/actions/workflows/ci.yml)

One remote MCP endpoint (`https://mcp.example.com/mcp`, Streamable HTTP) that
gives every AI client — Claude, Claude Code, ChatGPT, Gemini CLI, Grok/xAI,
Pete Qwen — the same policy-checked business tools, shared cross-client
memory, durable jobs, and consolidated reporting across the copackers /
bypete / offduty projects plus Acme and n0v8v operations.

Built to `docs/SPEC.md`. Status: deployment-sequence step 2 complete (isolated
gateway, auth, policy, memory, jobs, reports, connector adapters, tests);
steps 3–6 are host + credential work (`docs/DEPLOY.md`).

## Deployment

Two ways to run it:

- **Single host:** `docker compose up -d --build` behind a reverse proxy. See [docs/DEPLOY.md](docs/DEPLOY.md).
- **AWS:** Terraform for ECS Fargate behind a load balancer, with a GitHub Actions pipeline that builds, releases, smoke-tests and rolls back. See [infra/README.md](infra/README.md).

## Layout

| Path | What |
|---|---|
| `gateway/server.py` | MCP server (FastMCP, stateless Streamable HTTP) + bearer auth ASGI wrapper, `/healthz`, protected-resource discovery |
| `gateway/policy.py` | project × actor × action grants, daily budgets, cross-client effect keys, audit log |
| `gateway/memory.py` | shared memory: fact/decision/suggestion, provenance, optimistic versioning |
| `gateway/jobs.py` + `gateway/worker.py` | durable queue (SKIP LOCKED + leases, bounded retries), registered job types only, RULE_4 verification-or-unverified |
| `gateway/connectors/` | adapter framework; declarative REST connectors in `gateway/registry.yaml`, dedicated adapters for supabase (MAINDB/LEGACYDB/MCPDB), epicor (ACM/ACE/ACI), gmail (multi-account), ms365, vps fleet |
| `gateway/admin.py` | operator CLI: create-client / grant / revoke / list |
| `migrations/` | additive `gateway` schema (applied to Supabase project `your-gateway-project-ref`) |
| `docs/` | SPEC, CONNECTORS walkthrough, CLIENTS hookup guide, DEPLOY |

## Tools

`whoami`, `system_status`, `connections_status`, `connector_call`,
`memory_search`, `memory_record`, `memory_supersede`, `jobs_submit`,
`jobs_get`, `jobs_cancel`, `reports_get`.

Adding a REST connector = one entry in `gateway/registry.yaml` (env var names
only — no secret value ever appears in this repo, per SECURITY_BOUNDARIES).

## Quick start

```bash
python -m venv .venv && .venv/bin/pip install -r requirements.txt
cp .env.example .env   # fill server-side only
.venv/bin/python -m pytest tests/ -q
.venv/bin/python -m gateway.server
```

n0v8v LLC | GP3 methodology

> Company names, hosts and project references in this repository are fictional placeholders.
