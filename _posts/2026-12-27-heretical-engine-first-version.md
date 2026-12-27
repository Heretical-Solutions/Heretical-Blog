---
title: "Heretical Engine: the first version renders"
date: 2026-12-27 14:00:00 +0000
categories: [Workspace, Products]
tags: [engine, rendering, opengl, sdl2, ecs, modules, flyweight, multiworld, publication]
image:
  path: /assets/posts/2026-12-27-heretical-engine-first-version/first-render.webp
alt: "The Heretical Engine rendering showcase: a lit scene with a cube, two spheres, and a ground plane in an SDL2 window titled 'Heretical Renderer V2', beside the entity-format source and verbose frame logs"
---

The Heretical Engine has a rendering module, and for the first time the engine
actually renders something. The screenshot below is the first engine version: an
SDL2 window showing a lit scene — a checkerboard ground plane, a spinning cube
with an orbiting child sphere, and a bobbing sphere, lit by a directional sun —
running beside the entity-format source that describes it and the engine's
verbose frame logs.

![The Heretical Engine rendering showcase: a lit scene with a cube, two spheres, and a ground plane in an SDL2 window, beside the entity-format source and frame logs](/assets/posts/2026-12-27-heretical-engine-first-version/first-render.webp)

This is a milestone, not a finished engine. But it's the moment the engine
stopped being a skeleton and started being something you can see.

## What's in this version

The engine (`HereticalSolutions.Engine` 0.1.0-alpha.7) is a modular,
multi-world ECS engine built on the Heretical Framework. This release ships:

- **A rendering module** — a port of the `RenderingV2` prototype, restructured
  as three swappable engine modules:
  - `HereticalSolutions.Rendering` (core): the hardware-abstraction layer,
    21 render component types, and the full render system pipeline
    (transform hierarchy → projection → hierarchy resolve → bounds → culling →
    light collection → sort key → draw command build → submit → resource sync).
  - `HereticalSolutions.Rendering.OpenGL`: an OpenGL 3.3 core backend with
    three shader programs (unlit, bumped-diffuse, PBR).
  - `HereticalSolutions.Rendering.SDL2`: the SDL2 window host and a dedicated
    render thread with a `SyncAndWait` rendezvous.
- **A two-world ECS architecture**: a simulation world (authority, main thread)
  and a render world (projection, render thread), bridged by the Framework's
  `WorldBridge` which mirrors component data per frame. The engine's default
  "Simulation" world (id 0) is registered by the host; the render module
  registers a "View" world (id 1). Modules can register additional worlds —
  the upcoming rendering pipeline work will add more.
- **Flyweight intrinsics**: entities can declare flyweight (intrinsic) record
  bindings that persist through the engine's `.ent`/`.sce` archive formats,
  with a data model that mirrors the Framework's `PersistedIntrinsicRecord`
  shapes for universe-snapshot interoperability.
- **A rendering-showcase sample**: a "Game module" demonstrating the rendering
  module — a DI binder, a flow module wiring rendering into the engine's
  lifecycle, a scene loader, sim systems, and an archive baker/reader. The
  scene is authored as `.sce`/`.ent` data files, baked into a `.dat` archive,
  and loaded by the engine at runtime.
- **A toolchain CLI** (`HereticalSolutions.Toolchain`): build, layout (the
  `libs/` dependency-folder mechanism), bake-assets, compile-module,
  compile-mod, clean, and run commands — the stepping stone for the editor's
  build backbone.

## The module system

The engine's design principle is modularity: the engine compiles into a fixed
host application, and **modules are DLLs loaded at runtime** from a dedicated
`modules/` folder. This means:

- The game may run **headless** without the rendering module (on a server, for
  example) — delete the rendering DLLs and the core loop runs without them.
  This was verified: the app loads, wires, and runs with zero rendering
  errors when the rendering DLLs are removed.
- Rendering pipelines are **swappable** by replacing the corresponding module
  DLLs. The current OpenGL forward renderer is sufficient for mobile and
  sprite-based 2D; a deferred/PBR path (G-buffer, IBL with HDRIs, soft shadow
  maps, SSAO, HDR tonemapping) is planned as a separate module, and Vulkan
  support is planned as another.
- **Game code is itself a module** — a "Game module" loaded the same way as
  engine modules. The rendering-showcase is a Game module. This means game code
  can be hot-swapped by replacing the game DLL without recompiling the engine
  application. The editor stage will use this same mechanism for user-provided
  game code.

## Bugs found and fixed along the way

Getting the showcase to actually render surfaced three real bugs, each fixed
during integration testing:

1. **Module-loader type identity**: the engine's module loader resolved shared
   contracts only for `HereticalSolutions.*` assemblies. But `Arch` (a
   third-party ECS library the engine references and surfaces in its public API)
   also needed shared resolution — otherwise the module's assembly-load context
   loaded a second copy of `Arch.dll`, creating two distinct `Arch.Core.World`
   type identities and a signature-mismatch crash. Fixed by generalizing the
   rule to all engine-referenced assemblies.

2. **Ambient-only PBR output**: the scene initially rendered dark — the
   directional-light contribution was tiny by design for the showcase's PBR
   materials (metallic 0.9 cube, etc.) under the single-directional-light
   simplification with no IBL. Fixed with a hemispheric ambient fill that keeps
   the materials readable. A true IBL environment term is planned for the
   deferred path.

3. **Bundled SDL2 black window**: the bundled `Ultz.Native.SDL` library (actually
   an SDL 2.32.8 build) failed to map X11 windows on Linux/Mesa setups — the
   window was "created" (valid pointer, no error), the GL context went current,
   draws submitted per frame, but nothing ever appeared on screen. Fixed with a
   system-first SDL2 loader that prefers the system `libSDL2-2.0.so.0` and falls
   back to the bundled library.

## Publication

Everything is published to the Heretical-Solutions GitHub Packages feed and
built reproducibly:

- `HereticalSolutions.Engine` 0.1.0-alpha.7
- `HereticalSolutions.Rendering` / `.OpenGL` / `.SDL2` 0.1.0-alpha.1
- `HereticalSolutions.Engine.Messaging` 0.1.0-alpha.1

The engine and modules repos both have CI/publication pipelines (Woodpecker,
manual-triggered, with a cached CI image). The modules repo uses a per-package
git-diff publication model (`feed-state.json` tracks the last-published
version+commit per package, so only changed modules republish).

## What's next

The roadmap is documented in the engine's handoff bundle. The immediate next
steps:

- **Phase A**: a `GameIdentity` engine service (the window title comes from the
  game, not a hardcoded string), an `IEngineShutdownService` (the game runs
  until the user closes the window — no more `--duration`), and the `libs/`
  dependency-folder layout wired into every build.
- **Phase B**: Framework prerequisites — a `Handles` module (the universal
  pool-proof handle, extracted from the rendering module's `ViewHandle<T>`), a
  `TextureGeneration` module, an ECS hierarchy module, and namespace
  standardization.
- **Phase C**: rendering rework — a GLSL grammar port (ANTLR-checked-in parser
  for shader parameter extraction, eliminating manual uniform wiring), and the
  `Rendering.Deferred` module (G-buffer, PBR, IBL with Poly Haven HDRIs, soft
  shadow maps, SSAO, HDR tonemapping).
- **New engine modules** (parallelizable): Input (game-owned key bindings via
  TOML), Gizmo/Handles (ImGuizmo-style manipulation), Shell (Readline-based),
  Scripting (DiligentScript), Vulkan rendering, and a Mods folder for
  third-party module + content loading.

The engine is no longer a skeleton. It renders. Now it grows.