# Talos / Kubernetes upgrade review checklist

Use with `renovate-pr-triage` when a Renovate PR bumps `talos_version`, its
Packer default, or `kubernetes_version`. Merge is not the upgrade: the
foundation must build a Packer snapshot, then Terraform replaces every node
(control planes first, then home workers) per the runbook.

## Verify before trusting the PR body

- The Renovate release-notes block can be for the wrong release (a tag's
  changelog heading may point at the next alpha). Confirm the actual release
  with `gh release view vX.Y.Z -R siderolabs/talos --json body` and compare
  against the PR's assumed version.
- Read the upstream "What's new" / "Upgrading Talos" pages for the target
  minor; the generated PR body is not a substitute.
- Check the repo's runbook (`runbooks/cluster/upgrading-talos-and-kubernetes.md`)
  and the foundation's `locals.tf`: `talos_version`, `kubernetes_version`,
  `talos_config_contract`. The contract must stay on the running/last-tested
  value; raising it is a separate change that ports every config patch.

## Config-compatibility review (what to check against `talos.tf`)

- **PKI key-type changes:** new CAs generated for a new Talos contract may
  change key types (for example ECDSA P-384 / optional post-quantum). Existing
  clusters keep their CAs when `talos_machine_secrets` has
  `ignore_changes = [talos_version]` and the contract is unchanged. Do not run
  `talosctl gen secrets`, `gen config`, or `rotate-ca` as part of the upgrade.
- **trustd extended key-usage checks:** defaults often apply only to worker
  configs generated for the new Talos version; enable on workers only after all
  control planes run the new version.
- **containerd config format changes:** inspect for `CRICustomizationConfig` or
  custom containerd snippets. New versions can move `[metrics]`, `[grpc]`,
  `[ttrpc]`, `[debug]` into plugin sections; old sections are silently ignored.
- **ExtensionServiceConfig mount paths / multipath:** check every
  `ExtensionServiceConfig` in `talos.tf` for `configFiles[].mountPath`; new
  releases validate absolute/clean/unique/non-nested paths and can reject a
  node config at boot. A multipath extension config may need to move to
  `EtcFileConfig`.
- **kube-apiserver webhook settings:** new releases reject
  `KubeAuthorizerConfig` with `KubeConfigFile`, non-DNS authorizer names, and
  `authentication-token-webhook-*` `extraArgs`; check
  `KubeAPIServerConfig.extraArgs`.
- **TPM/CRI and volumes:** if CRI waits for the TPM lock, verify
  `talosctl get volumestatus` is `ready` for STATE, EPHEMERAL and every
  encrypted volume; unknown `diskSelector`s leave kubelet down. Check whether
  the change is already in the current patch release.
- **System disk / volume selectors:** check `UnattendedInstallConfig` and
  `UserVolumeConfig` selectors against the new boot-disk/system-disk model;
  home-worker data volumes are selected by size and must keep matching.
- **Deprecated config fields:** note what becomes deprecated (for example
  `.cluster.etcd`, `.machine.seccompProfiles`, ContainerConfig fields) even if
  it still works under the old contract; record the porting work for the next
  contract bump.
- **Kubelet defaults:** new image GC thresholds (e.g. 75/65) apply if the
  kubelet config does not set them; expect unused-image GC on fuller nodes.
- **SELinux / hostPath:** check whether any workload mounts `/etc/kubernetes`
  from the host before assuming SELinux changes are harmless.
- **IPVS / kube-proxy:** if kube-proxy is disabled and Cilium replaces it,
  kernel IPVS module changes are irrelevant; check the CNI config rather than
  assuming.

## Kubernetes bundled with the Talos release

- Read the Kubernetes release's removals/deprecations. Check whether the repo
  sets `--feature-gates`, `cgroupDriver`, pod-level resources, or removed APIs.
- Check the CNI's upstream compatibility matrix. Cilium 1.20 is e2e-tested only
  against Kubernetes 1.33–1.36; staying on 1.37/1.38 is outside the tested
  matrix even if it currently works. Note the gap and plan the CNI upgrade.

## Tooling and execution order

- Update the workstation `talosctl` to the target version before rolling when
  the release changes redaction (older clients may need `os:admin` for newly
  sensitive resources) or removes `talosctl gen` subcommands.
- Build the Packer snapshot: `packer init . && packer build -var talos_version=vX.Y.Z .`
  from `hetzner/cloud/cluster/foundation/packer/talos`; `images.tf` selects the
  snapshot by its label. Home-worker nocloud image is fetched by Terraform.
- `terraform plan` must replace only control-plane/home-worker servers and the
  expected TLS/config resources; stop if it touches
  `talos_machine_secrets.machine_secrets` or unrelated resources.
- Dry-run each rendered node config (`talosctl validate`, then
  `talosctl apply-config --dry-run`) and expect only version-bearing lines to
  differ; any other diff needs an explanation first.
- Roll one node at a time: etcd snapshot, drain, targeted apply, verify etcd
  members/health and `kubectl --server=https://<cp-ip>:6443 auth whoami`.
