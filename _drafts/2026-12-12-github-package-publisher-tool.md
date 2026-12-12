---
title: "Github Package Publisher: bulk-publishing GitHub packages without an API"
date: 2026-12-12 05:00:00 +0000
categories: [Workspace, Products]
tags: [github, packages, userscript, tampermonkey, firefox, automation, tooling]
source:
  repository: Heretical Development workspace
  publication: https://heretical-solutions.github.io/Heretical-Documentation/
  idempotency_key: github-package-publisher-tool-2026-12-12
image:
  path: /assets/posts/2026-12-12-github-package-publisher-tool/packages-scan.webp
  alt: "GitHub organization Packages listing with the Github Package Publisher panel showing a dry-run scan result of 116 private candidate packages and the Scan, Publish all, and Publish one buttons"
---

<!-- EDITORIAL DRAFT — NOT APPROVED FOR PUBLICATION. Do not promote to _posts/ until a
human reviewer has checked the text below. -->

The workspace product registry gained a small tool this week: **Github Package
Publisher**, a Tampermonkey userscript that bulk-changes the visibility of GitHub
Packages to public. It exists because an operation that looks trivial — flipping a
package from private to public — has no supported automation path at all.

## Why this tool exists

The Heretical Framework publishes its NuGet packages to the organization's GitHub
Packages registry. Publishing them publicly one at a time through the web UI is
slow, and the organization has well over a hundred packages. The obvious
automation route — the GitHub REST API — turns out to be a dead end: the Packages
API can list, inspect, delete, and restore packages, but there is **no endpoint for
changing package visibility** for any token type. Public issues and third-party
scripts confirm it: visibility changes are web-UI-only.

That leaves exactly one reliable path: the web UI itself, driven inside a logged-in
browser session. A userscript is the natural fit — it runs where the session lives,
needs no personal access token, and can perform precisely what a human would click.

## How it works

The script detects whether it is running on an organization or a personal account
from the page URL, then scans every page of the package listing and keeps only the
packages that are still private. Already-public packages are never touched.

Before anything changes, the tool shows the full candidate list and requires
explicit confirmation, because the operation is **irreversible** — GitHub does not
allow a public package to be made private again. Then it walks the list
sequentially. For each package it opens the package settings page, checks whether
the package is already public, and otherwise drives GitHub's real "Change package
visibility" dialog: select Public, type the package name into the confirmation
field, and click the confirm button. After GitHub processes the change, the tool
verifies the new state on the next page load before moving on. If a package fails
to become public after three attempts, the run stops and reports the error instead
of looping.

![GitHub organization Packages listing with the Github Package Publisher panel showing a dry-run scan result of 116 private candidate packages and the Scan, Publish all, and Publish one buttons](/assets/posts/2026-12-12-github-package-publisher-tool/packages-scan.webp)

The dry-run scan: the panel lists every private package it would publish, and
confirms nothing has changed yet.

![GitHub's Change package visibility dialog with Public selected and the package name typed into the confirmation field, under the tool's red processing banner](/assets/posts/2026-12-12-github-package-publisher-tool/visibility-dialog.webp)

The dialog the tool drives: Public selected, the package name typed into the
confirmation field, ready for the confirm button.

![Package settings page with the tool's green banner reporting a package published and 115 packages remaining in the run](/assets/posts/2026-12-12-github-package-publisher-tool/publish-progress.webp)

Progress reporting during a run: each completed package is announced with the
number still pending.

## The development story is the interesting part

Getting a userscript to drive GitHub's UI correctly took more iterations than the
tool's size suggests, and each failure mode taught something:

- **Submitting the form directly** (bypassing the button) tripped GitHub's
  server-side checks and produced 500 errors.
- **Clicking the confirm button in a wait-and-check loop** created retry loops:
  the page reload, the handler re-entered, and the click happened again.
- **Navigating manually after submitting** raced GitHub's own redirect and lost
  the run state mid-flight.

The version that works behaves like a careful human: check the current state first,
drive the real dialog, click the real buttons, let GitHub's own form submission and
redirect happen, and verify the result on the next page load. Every step is logged
to a persistent buffer, so a failed run can be diagnosed after the fact even though
the browser console is cleared on navigation.

## Safety model

Because the change is permanent, the tool is built around restraint:

- Dry-run scan is the default; nothing changes without an explicit confirm.
- Already-public packages are always skipped, so re-running is safe.
- The confirmation gate always shows the full list before applying.
- The run supports pause and stop, and is resumable.
- The script never auto-runs on page load.
- Failures park the run on a dedicated stop page with the error and resume/discard
  options, rather than retrying in place.

## Where it lives

The tool is registered as a first-party product in the workspace under
`products/firefox-plugins/`. Its repository is public:
[Heretical-Solutions/Github-Package-Publisher](https://github.com/Heretical-Solutions/Github-Package-Publisher),
with a README, agent instructions, and a dedicated safety document. It is a single
userscript file with no build step and no dependencies.