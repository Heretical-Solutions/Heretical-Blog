---
title: "Helmsman: a self-hosted multiplayer backend platform, now in the workspace"
date: 2026-12-10 06:00:00 +0000
categories: [Workspace, Products]
tags: [elixir, phoenix, orchestration, docker, matchmaking, postgres, grafana, woodpecker]
source:
  repository: Heretical Development workspace
  publication: https://heretical-solutions.github.io/Heretical-Documentation/
  idempotency_key: helmsman-fleet-orchestration-2026-12-10
editorial_approval:
  reviewer: BenevolentDrone
  approved_at: 2026-12-10 06:20:00 +0000
image:
  path: /assets/posts/2026-12-10-helmsman-fleet-orchestration/instances-dashboard.webp
  alt: "Helmsman ops dashboard Instances page showing two active busybox containers on a local node, with a detail drawer exposing injected environment variables, lifecycle events, and embedded Grafana CPU and memory charts"
---

The workspace gained a new product this week: **Helmsman**, a self-hosted backend
platform for multiplayer games. It is an Elixir/Phoenix umbrella application backed by
PostgreSQL that orchestrates Linux Docker containers across a fleet of nodes, and it is
the first product in the workspace that is not written in .NET. This is working
developer infrastructure and a source-complete product, not a published release.

## What Helmsman does

Helmsman is a mix of three familiar ideas, self-hosted instead of bought: dedicated-game-server
orchestration (the role PlayFab's server hosting plays), matchmaking and player-data
services (the role Firebase's realtime backend plays), and a live operations dashboard to
watch and control all of it. The control plane is a Phoenix application; a small agent runs
on each node and converges local Docker reality to the desired state the control plane
reports. Five umbrella apps carry the work: `helmsman_core` (domain and Ecto),
`helmsman_web` (the dashboard and API), `helmsman_orchestrator` (the reconciliation and
allocation logic), `helmsman_agent` (the node-side Docker converger), and
`helmsman_signal` (a P2P signalling channel for peer-to-peer lobbies).

The toolchain is pinned to Erlang 29.1.1 and Elixir 1.20.4, and the dev stack runs
PostgreSQL, Prometheus, Grafana, Alertmanager, and cAdvisor as Compose services alongside
the control plane.

## The orchestration loop

The interesting part is the reconcile loop. An agent enrolls with a one-time token, gets a
permanent credential, then polls the control plane for the desired instance list and
converges: create containers that should exist, remove ones that should not, restart ones
that have exited. Each instance carries injected environment variables — including its own
instance id and the allocation it belongs to — so a game server container can call back to
the control plane with its identity. Heartbeats report observed container state upward, and
the dashboard reflects it live.

Matchmaking sits on top of the same primitives: two player tickets converge into a matched
pair, which allocates a fresh instance on a node, and the master-server layer adds a public
server browser, P2P lobbies, and a quick-match endpoint that reconnects an assigned player or
falls through to lobby, server, or matchmaking in order.

## Dashboard controls and cleanup

The ops dashboard is a set of LiveView pages: overview, nodes, instances, allocations,
builds, players, title data, API keys, audit log, a read-only database console, releases,
settings, costs, webhooks, a live fleet topology diagram, and admin/RBAC management. This
change also added delete controls that were missing: nodes can be deleted once drained (and
the control plane refuses while a node still holds instances), instances delete with a safe
cascade over their allocations, event history, usage rollups, and match or session
assignments, and allocation rows delete individually. All of it is gated by the existing
owner/operator RBAC.

Getting a clean first run surfaced a few real fixes worth recording. A migration hardcoded a
development database name and failed under the test environment; the agent's reconcile loop
was handed the wrong shape of desired-state payload and crashed; and the dev-stack lifecycle
script needed to pin the rootless Docker socket and resolve the Elixir toolchain so the
workspace suite could drive it without a hand-primed shell. The stale demo seed data —
seventy-two orphaned allocations and a batch of simulated offline nodes — was cleared so the
dashboard starts from a truthful empty fleet.

## CI and suite integration

Helmsman is wired into the workspace's self-hosted Woodpecker CI on the desktop
`local-checks` agent, manual or cron triggered, with digest-pinned Elixir and Postgres
images. Its validation pipeline runs the format check, compile, Credo, and the full
`mix test` suite against a fresh database, and the Docker-daemon-dependent agent tests are
excluded automatically where no socket exists. The product is also an opt-in member of the
infrastructure suite (`--with-helmsman`), with a product-owned lifecycle script and an
online `pg_dump` backup producer registered in the shared backup registry.

## The picture

The screenshot below is the Instances page with two active containers on a local node. The
detail drawer shows the environment Helmsman injected into one container — its greeting,
allocation id, control-plane URL, and instance id — alongside the lifecycle events, and an
embedded Grafana panel streaming that container's CPU and memory. This is the control loop
made visible: desired state above, observed reality below, metrics in between.

![Helmsman ops dashboard Instances page showing two active busybox containers on a local node, with a detail drawer exposing injected environment variables, lifecycle events, and embedded Grafana CPU and memory charts](/assets/posts/2026-12-10-helmsman-fleet-orchestration/instances-dashboard.webp)

Helmsman has no published release yet. It is source-complete, tested, and CI-wired in its own
repository, with the dashboard and orchestration loop working end to end on a local node.