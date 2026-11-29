# GPU workloads

The [`gpu` component](../../kubernetes/components/gpu/) installs node-feature-discovery and
the gpu-device-plugin. Every cluster pulls it in from `apps/<cluster>/operators/kustomization.yaml`.

NFD labels every node with a display-class PCI device `gpu.bwees.dev/present=true`,
plus `gpu.bwees.dev/quicksync=true` for Intel or `gpu.bwees.dev/rocm=true` for AMD.
The gpu-device-plugin DaemonSet runs on those nodes and advertises two resources,
each shared by up to 16 pods:

- `gpu.bwees.dev/render`: `/dev/dri/renderD*`, for Vulkan and VA-API on any vendor.
  Jellyfin, Immich, Magpie and Whisper use it.
- `gpu.bwees.dev/rocm`: `/dev/kfd` plus the render node, so it only exists on AMD
  nodes. Immich ML uses it.

These are shared access slots, not GPU memory or compute reservations. On a host
with multiple GPUs the plugin hands out one render device and does not prefer a
discrete GPU.

## hail-mary placement

- Jellyfin selects `gpu.bwees.dev/quicksync` because its transcoding is configured for QSV.
- The Magpie agent DaemonSet selects `gpu.bwees.dev/present`, so it runs one agent per GPU node.
- Whisper is pinned to xenonite: large-v3-turbo-q5_0 was about 18 times slower on
  grace's Intel HD 630 in isolated inference tests.
- Immich ML and fenrir game pods are also pinned to xenonite (AMD).
