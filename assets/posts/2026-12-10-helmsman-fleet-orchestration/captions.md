# Media provenance — Helmsman fleet orchestration

Post: `2026-12-10-helmsman-fleet-orchestration`

## `instances-dashboard.webp`

- Origin: factual owner-supplied screenshot of the Helmsman ops dashboard Instances page,
  captured 2026-12-10. Original input filename: `2026-12-10_07-50.png` in the operator's
  local sharing folder; its machine-local path is intentionally not published.
- Capture dimensions: original 1919 × 893 pixels; published crop 1689 × 893 pixels.
- Modification: cropped the leftmost 230 pixels to remove the navigation sidebar, which
  carried the signed-in account email address; converted PNG to lossy WebP at quality 88.
  No crop of the content pane, retouching, annotation, text change, or compositing was
  applied to the retained region.
- Visible content: the Instances table (two active `busybox:latest` containers on a local
  node with Stop and Delete controls), a detail drawer showing the environment variables
  injected into one container (a greeting, allocation id, control-plane loopback URL, and
  instance id), the container's lifecycle events, and an embedded Grafana panel streaming
  CPU and memory for the selected instance. The control-plane URL is a loopback address on
  the developer's own machine, not a live private endpoint. No credentials, access token,
  private source path, private repository identifier, customer data, or account identifier
  is visible after the sidebar crop.
- Interpretation: the image is an illustrative demonstration of the Helmsman control loop —
  desired state, observed container reality, and live metrics. It is not evidence of any
  published release; the article does not claim this deployment is a product release.
- Alt text: Helmsman ops dashboard Instances page showing two active busybox containers on
  a local node, with a detail drawer exposing injected environment variables, lifecycle
  events, and embedded Grafana CPU and memory charts.
- Caption: the control loop made visible: desired instances above, the container detail
  drawer with injected environment and lifecycle events in the middle, and live Grafana CPU
  and memory charts below.

## Authorship and licensing

- Screenshot supplied by Heretical Solutions for publication under this repository's MIT
  license, consistent with its authored editorial content.
- The image depicts the Helmsman dashboard and the upstream Grafana interface it embeds.
  No upstream source, executable, icon file, or library is separately distributed with this
  post. No license is claimed for Grafana's interface.
- No generated illustration, stock imagery, or promotional artwork is included.