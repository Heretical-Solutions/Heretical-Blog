---
title: "Heretical Framework migration complete: the full package suite is published"
date: 2026-12-25 00:30:00 +0000
categories: [Workspace, Framework]
tags: [framework, nuget, upm, unity, packages, migration, dotnet]
source:
  repository: Heretical Development workspace
  publication: https://heretical-solutions.github.io/Heretical-Documentation/
  idempotency_key: framework-migration-complete-2026-12-25
editorial_approval:
  reviewer: BenevolentDrone
  approved_at: 2026-12-25 00:42:00 +0000
image:
  path: /assets/posts/2026-12-25-framework-migration-complete/unity-package-manager.webp
  alt: Unity 7 Package Manager listing the public Heretical Solutions Unity packages installed from Git next to a running MSDF text demo
---

The long migration of Heretical Framework from a single Unity project monorepo into an
independently packaged library suite is complete. The public
[Heretical Framework repository](https://github.com/Heretical-Solutions/Heretical-Framework)
now carries the full published suite: **248 public NuGet packages** at the coordinated
`0.1.0-alpha.1` pre-release, plus **62 Unity (UPM) packages** for the Unity 7 CoreCLR
profile. This is a publication milestone, not a stable-release declaration.

## From one assembly to many packages

The source audit rejected the old umbrella-`Core` concept. Every accepted engine-independent
module now has its own project, package, tests, dependency declarations, and source provenance.
Interfaces and implementations stay separate — including asynchronous contract packages — and
generation suffixes such as `V2` and `V3` were removed from target module, project, namespace,
and package identifiers while the original source paths and hashes remain available in the
per-module migration records.

Engine-independent packages target `net10.0` only, building with ordinary `dotnet` commands and
no Unity-generated project or `.meta` payload. The target-framework policy was an explicit,
owner-approved product decision, not a side effect of the toolchain.

## Unity support as adapters, not dependencies

Unity integration is delivered as separate UPM packages rather than being folded into the
engine-independent cores. The shared contracts stay in the `net10.0` NuGet packages, while
profile-specific Unity adapters — including the Unity 7 CoreCLR family — are distributed as
Git-URL UPM packages. A consumer installs one selected profile per dependency graph and does
not load two builds of the same public types.

![Unity 7 Package Manager listing the public Heretical Solutions Unity packages installed from Git next to a running MSDF text demo](/assets/posts/2026-12-25-framework-migration-complete/unity-package-manager.webp)
*The Unity 7 Package Manager showing the public Heretical Solutions Unity packages installed
from Git, beside a running MSDF text demonstration.*

## Provenance, validation, and manual publication

Each imported module records its exact source revision, original path/hash, target path/hash,
and authored files in its `migration.json`, so provenance is reproducible rather than assumed.
Validation runs on the pinned Woodpecker CI toolchain, and publication remains a separate,
manually authorized step: there is no automatic publication on merge, no automatic
latest-version selection, and no scheduled deletion of old versions.

![GitHub Packages list showing several public Heretical Solutions Framework packages with download counts](/assets/posts/2026-12-25-framework-migration-complete/github-packages.webp)
*The published Heretical Solutions NuGet package train in GitHub Packages, shown as a partial
list view of the public packages.*

## Limitations and next steps

The suite is a coordinated `0.1.0-alpha.1` pre-release. No stable compatibility promise,
public-API freeze, or Unity player-platform support is implied by this publication. The
package API confirms 248 current public package IDs; the screenshots above are partial list
views and are not package-count proofs.

The [package versioning guide](https://github.com/Heretical-Solutions/Heretical-Framework/blob/master/docs/package-versioning.md)
and the [Unity CoreCLR plan](https://github.com/Heretical-Solutions/Heretical-Framework/blob/master/docs/unity-coreclr.md)
in the public repository document the coordinated SemVer policy, the net10.0-only target, and
the build-time NuGet-to-UPM projection used for Unity dependency packages.