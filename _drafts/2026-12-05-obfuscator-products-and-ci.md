---
title: "Two new workspace products: an obfuscator, a deobfuscator, and a round-trip CI gauntlet"
date: 2026-12-05 22:00:00 +0000
categories: [Workspace, Products]
tags: [dotnet, obfuscation, deobfuscation, ci, woodpecker, submodules, developer-tools]
source:
  repository: Heretical Development workspace
  publication: https://heretical-solutions.github.io/Heretical-Documentation/
  idempotency_key: obfuscator-products-and-ci-2026-12-05
image:
  path: /assets/posts/2026-12-05-obfuscator-products-and-ci/ilspyx-metadata-error.webp
  alt: "A decompiler window showing an obfuscated .NET assembly as unreadable binary with an internal error dialog stating the PE file does not contain any managed metadata"
---

<!-- EDITORIAL DRAFT — NOT APPROVED FOR PUBLICATION. Do not promote to _posts/ until a human
reviewer has checked the text, the screenshot, and its provenance record in
`assets/posts/2026-12-05-obfuscator-products-and-ci/captions.md`. -->

The workspace gained two new products this week, and they are deliberately paired:
**HiddenObfuscator** obfuscates compiled .NET assemblies so casual reverse engineering
gets hard, and **CrouchingDeobfuscator** is its mirror — an audit tool that reads
obfuscated output back and grades how well it is protected. The pairing is the point:
the obfuscator's own test suite proves its output survives a full attack-and-recovery
cycle against the deobfuscator, and the deobfuscator's round-trip suite runs where both
products sit side by side, in the workspace integration checkout.

## What the two tools do

HiddenObfuscator is a post-build CLI for managed `net8.0` assemblies. It layers four
protection passes over a compiled DLL: identifier renaming, string encryption,
control-flow flattening, and a procedural virtualization pass that rewrites selected
methods into an instruction stream executed by a small injected runtime. Every run also
emits a secret mapping file that reverses the scramble for stack traces and debugging —
the file that must never ship with a release.

CrouchingDeobfuscator takes the other side. It scans an assembly and grades the
protection it finds (a fully virtualized, renamed, string-encrypted HiddenObfuscator
output lands in its top tier), decodes recovered strings, folds flattened control flow,
deobfuscates virtualized methods where the instruction patterns are lift-able, and
decompiles what remains into readable C#. It is explicitly a readability and audit
tool, not a cracking tool — and its documentation is written for a curious beginner
rather than a reverser.

## The round-trip gauntlet

The most interesting engineering artifact here is not either tool alone but their test
harness. The deobfuscator's suite stages copies of sample applications, obfuscates them
with the real obfuscator in-process, runs the full recovery pipeline against the result,
and asserts that the cleaned program behaves identically to the golden one. That is a
much stronger correctness claim than unit tests on either side: if an obfuscation pass
breaks behavior, or the recovery misreads the scramble, the gauntlet fails.

Wiring that into CI surfaced two real problems, both fixed before this change was
merged. First, three round-trip tests hardcoded Windows executable names and failed on
the Linux CI agent; they now resolve the platform-appropriate apphost, and all twenty
round-trip tests plus the obfuscator's own twenty-six pass on Linux. Second, the suite
only compiles where the sister product checkout exists — so it lives in a dedicated
workspace integration pipeline rather than either product repository, which builds and
tests itself standalone.

## A dedicated obfuscation pipeline for future products

Future products are planned to run their releases through the obfuscator so shipped
assemblies carry at least a baseline of defense against casual reverse engineering. To
make that a pipeline step rather than a manual ritual, the obfuscator repository now
carries a reusable driver script: point it at built DLLs, give it an output directory,
optionally name methods to virtualize or identifiers to preserve, and it builds the CLI
and produces obfuscated assemblies plus mappings. The obfuscator's own CI runs that
script against its sample applications as a demonstration and regression check.

The workspace CI picture after this change: four new linted pipelines — the obfuscator's
build-and-test validation and its dedicated obfuscation pipeline, the deobfuscator's
standalone build, and the workspace-level round-trip integration run — all on the
self-hosted desktop agent, manually or cron triggered, with digest-pinned toolchain
images.

## The picture: why bother

The screenshot below is the argument for the whole endeavor in one frame: an obfuscated
assembly opened in a decompiler, showing unreadable binary noise and a metadata error
because the decompiler cannot make sense of it anymore. Casual inspection ends here.
The counter-argument lives in the deobfuscator's repository: a determined attacker with
the right tools and time still recovers structure — which is exactly what the audit
tiers measure, and exactly why the round-trip suite exists.

![An obfuscated .NET assembly in a decompiler window: binary noise with an internal error dialog reporting that the PE file does not contain any managed metadata]({{ '/assets/posts/2026-12-05-obfuscator-products-and-ci/ilspyx-metadata-error.webp' | relative_url }})

Neither product has a published release yet; both are source-complete, tested, and
CI-wired in their own repositories. The obfuscation pipeline is available now for other
products to adopt as a post-build step.