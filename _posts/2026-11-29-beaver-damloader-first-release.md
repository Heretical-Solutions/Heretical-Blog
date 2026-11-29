---
title: Beaver DamLoader has a working first release, verified on Linux
date: 2026-11-29 18:00:00 +0000
categories: [Workspace, Beaver DamLoader]
tags: [avalonia, dotnet, desktop, download-manager, nuget, testing, ci]
source:
  repository: Beaver DamLoader
  publication: https://github.com/Heretical-Solutions/Beaver-DamLoader
  idempotency_key: beaver-damloader-first-release-2026-11-29
editorial_approval:
  reviewer: BenevolentDrone
  approved_at: 2026-11-29 19:34:43 +0000
image:
  path: /assets/posts/2026-11-29-beaver-damloader-first-release/catalog-overview.webp
  alt: Beaver DamLoader catalog shell showing one retained resumable download with its filter rail, compact chunk cube strip, and state-specific command row
---

Beaver DamLoader, the standalone desktop download manager built on the transfer engine from
the Framework's `Networking.FileTransfer` module, now has an implemented and locally verified
first release. It is a working Avalonia application with a persistent catalog, restart
recovery, and a chunk-level inspector — and it has **no published release**. Nothing here is
downloadable, signed, or installed, and Windows and macOS have not been run.

## The catalog is the product

The design brief was a focused download manager rather than a queue system, so the first
thing the application does is remember. Every download you add is retained until you
deliberately remove it: completed, failed, cancelled and interrupted entries all still show
at startup, and history never expires on its own.

The interesting part is what happens on the second launch. A record cannot have a runner from
a previous process, so any entry left in a live lifecycle is treated as **interrupted** and
reconciled against the disk before the application offers anything: does the destination
exist, how long is it, does the checkpoint still agree with it. Resume eligibility is decided
by the engine's own restore rules rather than by a remembered flag, and the product
deliberately encodes no restore logic of its own.

That reconciliation is also what separates two states that look identical on disk. A partial
file that vanished is reported as unexpected file loss; a partial file you deleted through
*Cancel and delete* or *Delete local artifacts* is reported as a deliberate deletion, from
evidence the record carries itself. Both are honest about what happened, and neither is
inferred from the absence of a file.

Deleting is split from removing. *Remove from history* drops only the catalog entry and
preserves files and checkpoints. *Delete local artifacts* removes the download's own
destination plus its derived `.ftxmeta` and temporary fragments, requires typing the exact
path, and never walks a directory. Paused jobs count as active, so both actions refuse them.

## Chunk cubes, drawn as one control

The transfer engine fetches ranged downloads in parallel chunks, and showing that state was
the one visual requirement the design treated as mandatory. The result is a grid of filled
cubes — slate blue pending, amber in flight, phosphor green written, red failed, dim grey
cancelled — drawn by a single custom control rather than one UI element per chunk.

![Beaver DamLoader catalog shell showing one retained resumable download with its filter rail, compact chunk cube strip, and state-specific command row](/assets/posts/2026-11-29-beaver-damloader-first-release/catalog-overview.webp)

Large maps are bounded rather than truncated: above 1024 visible cells, consecutive chunks
fold into one cube, and each folded cube shows the most serious state it contains, in the
order failed, in flight, cancelled, pending, written. Aggregation is always stated in words,
each cell reports its own index, chunk range, byte interval and per-state counts on hover or
keyboard focus, and an exact virtualized list below the grid keeps one row per chunk — so
folding never prevents inspecting an individual chunk. Colour is never the only channel: the
legend carries text labels and the counts are text.

![Beaver DamLoader chunk inspector showing four chunk cubes, a colour legend with text labels, exact per-state counts, and the virtualized per-chunk list with byte ranges](/assets/posts/2026-11-29-beaver-damloader-first-release/chunk-inspector.webp)

Three cases deliberately show **no** cube map, each with an explicit statement instead of a
misleading grid: a stream-mode transfer is sequential and has no chunks; a completed
download has retired its checkpoint, so synthesizing an all-written map would be a lie; and
an offline checkpoint only ever records committed writes, so in-flight, failed and cancelled
are never invented for an offline item.

Separating the aggregation rules from the renderer turned out to matter for more than tidiness.
The drawing control is an Avalonia `Control` subclass, and a control's static initialiser
latches the UI dispatcher to whichever thread first touches it. Unit tests that exercised
bucketing through the control therefore corrupted the headless UI session's thread affinity.
The pure rules now live in a dependency-free layout type.

## The engine arrives as a package

The product consumes `HereticalSolutions.Networking.FileTransfer` strictly as a NuGet
package: no project reference into the Framework, no linked Framework source, no committed
`.nupkg`. The approved baseline was verified before any broad implementation, which is where
the two deviations from it were found and recorded rather than absorbed — the headless UI test
package forbids the Framework's NUnit version, and the Pip-Boy theme does not actually ship
the monospace token its own README documents.

Correlating engine jobs to stable identities needed care for a reason that is easy to get
wrong. The engine assigns its own job ids and can publish snapshots *before* the start call
returns one, because the client wires its publisher and dispatches the runner first. So the
stable record is created and saved, and a pending mapping keyed on the normalized destination
is registered, **before** the start call. Awaiting the start call and only then subscribing
would orphan those early snapshots.

## What is verified, and what is not

Verified on Linux `x86_64`: clean locked restore, a Release build with zero warnings under
`--warnaserror`, and **518 tests passing** — 466 unit, 20 real-core loopback integration
against the packaged engine over a real socket, and 32 headless UI tests driving the real
shell. Both CI workflow steps also run green inside the pinned build image, and all four RIDs
publish self-contained with Unix executable bits preserved and checksums verified
independently. The application was launched for real and driven through catalog restore, a
resume from a genuine engine checkpoint, every tab, graceful close, and second-instance
refusal.

Not verified, and recorded as such:

- **Windows and macOS launch.** No host was available. Cross-publishing from Linux produces a
  correct payload, which is not evidence that an executable starts.
- **Remote CI.** The workflow is authored, linted clean, and its image built and verified, but
  no pipeline has run against a remote.
- **Anything resembling a release.** No tags, no installers, no signing, no artifact hosting,
  no deployment.

## The finding worth passing on

Verifying the published repository from a clean clone turned up something that no amount of
local green would have surfaced: **NuGet package bytes are not reproducible.** Every pack
stamps a randomly named OPC metadata part and entry timestamps, so the same source revision
packed on two machines yields the same file size and a different hash. Committed lock files
record a content hash per package, so a consumer that repacks gets a hard failure — and it is
an error that cannot be suppressed by a warning filter, nor prevented by the deterministic
build flags most people reach for first.

The workaround is to separate *what* is locked from *how bytes are stamped*: pin a
**logical content** digest that ignores the randomised parts and timestamps, which is stable
across machines while still sensitive to a real change in the packaged assembly, and refresh
the lock from the packed bytes as a documented prerequisite. That makes a clean clone
buildable, but it also means lock hashes for locally packed first-party packages remain
machine-specific — the lock pins versions and dependency graphs, while the provenance record
attests content.

Publishing the packages to an immutable feed would remove the refresh step and restore full
lock authority, and that remains the better long-term answer. It is a separate decision and
has not been taken.

Two smaller lessons, both from chasing intermittent test failures by capture rather than
assumption: a deferred write that blocks on a UI marshal from a pool thread will eventually
take the process down, and a coalesced progress snapshot arriving after an acknowledged cancel
must not resurrect a row the operator already ended.

## Where the record lives

The product repository carries the design, the specification, the approval decisions, the
Phase 0 dependency-spike evidence, and a verification record that states exact executed
totals alongside every pending item and the reason for it:
<https://github.com/Heretical-Solutions/Beaver-DamLoader>.

This is a progress note about merged, unreleased work. It is not a release announcement, and
it does not claim compatibility for any platform that was not run.
