# Media provenance — Beaver DamLoader first release

Post: `2026-11-29-beaver-damloader-first-release`

Both images are factual screenshots of the application itself, captured on the developer's
Linux workstation from the built product. Neither is a mock-up, generated illustration, or
stock imagery.

## `catalog-overview.webp`

- Origin: screenshot of the running Beaver DamLoader shell, captured 2026-11-29. The
  application was launched with a deliberately neutral download manager data root under
  `/tmp`; that path is not visible in the image and is intentionally not published.
- Capture method: window client area only. No window-manager title bar, desktop chrome,
  taskbar, file-manager background, or account identifier is included, so no crop was
  required to remove one.
- Dimensions: 1280 × 800 pixels, the application's default window size.
- Modification: converted PNG to WebP at quality 88. No content was edited, retouched,
  annotated, or composited.
- Visible content: the catalog shell with one retained download entry reconciled at startup
  as "Partially downloaded — resumable", the filter rail with per-status counts, the sort
  selector, the search box, the compact per-row chunk cube strip, the Overview tab with its
  state-specific command row, and the footer status line. The entry's source URL is
  `https://example.test/…`, a reserved documentation domain, not a live endpoint.
- Disclosure: the Details tab, which would print a machine-local destination path, was
  deliberately not captured. No credential, token, private host, customer data, or secret
  payload is visible.
- Alt text: Beaver DamLoader catalog shell showing one retained resumable download with its
  filter rail, compact chunk cube strip, and state-specific command row.
- Caption: the shell restores the catalog at startup and reconciles each entry against the
  disk before offering any command.

## `chunk-inspector.webp`

- Origin: screenshot of the same running application with the Chunks tab open, captured
  2026-11-29, from the same neutral data root.
- Capture method: window client area only, as above; no crop required.
- Dimensions: 1280 × 800 pixels.
- Modification: converted PNG to WebP at quality 88. No content was edited.
- Visible content: the chunk inspector for the same entry — the aggregation statement
  ("4 chunks, one cube each"), exact per-state counts, the offline-checkpoint notice, the
  five-swatch colour legend with text labels, the cube map itself showing two written and two
  pending chunks, the hover/focus read-out line, and the virtualized exact chunk list with
  per-chunk byte ranges and the state filter.
- Disclosure: no machine-local path, credential, token, private host, or secret payload is
  visible. The source URL is the reserved `example.test` domain.
- Alt text: Beaver DamLoader chunk inspector showing four chunk cubes, a colour legend with
  text labels, exact per-state counts, and the virtualized per-chunk list with byte ranges.
- Caption: the chunk inspector renders each chunk as a coloured cube, states its aggregation
  and per-state counts in words, and keeps an exact per-chunk list so aggregation never hides
  an individual chunk.

## Authorship and licensing

- Both screenshots were produced by Heretical Solutions and are supplied for publication
  under this repository's MIT license, consistent with its authored editorial content.
- The images depict the Heretical Solutions Beaver DamLoader interface, whose source is in
  its own public product repository under the MIT license. No third-party source, executable,
  artwork file, or library is separately distributed with this post.
- The interface is rendered with the Pip-Boy Avalonia theme and the Avalonia UI framework
  (both MIT); the screenshots show no third-party artwork, icons, or bundled media assets.
  Applicable notices ship inside the product's own dependency records, not with this post.
- No generated illustration, stock imagery, or promotional artwork is included.
