# CDI

The operator manifests are vendored unmodified from the upstream release:

- Source: <https://github.com/kubevirt/containerized-data-importer/releases/tag/v1.66.1>
- `app/operator.yaml`: `cdi-operator.yaml`
  - sha256 `c7d92bd1b2ee1a3952a5990000437c08d58109f31c0bd48ab6188ec27a13e224`
- `app/cr.yaml`: `cdi-cr.yaml`
  - sha256 `a497f90de608c1df26f9ee4095289373f17132d74a2042ca03e00c17c964f8a7`

To upgrade, replace both files with the assets from the new release and update
this table. Local changes go in the patches in `app/kustomization.yaml`.
