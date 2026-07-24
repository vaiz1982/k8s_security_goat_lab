# Hubble UI — service map / flow graph

Shows a live animated graph of which pods/services are talking to which -
better for visualizing lateral movement and blast radius than for reading
individual payloads.

> Requires Cilium as the cluster's CNI. If your cluster uses a different
> CNI (e.g. kindnet on plain `kind`, or your cloud provider's default),
> you'll need to install Cilium alongside/replacing it, or run this on a
> fresh `kind` cluster created with Cilium as the CNI. This is the one
> component in this lab that isn't "just apply a manifest."

## Fresh kind cluster with Cilium (recommended path)

1. Create a kind cluster config file `kind-config.yaml`:
```
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
networking:
  disableDefaultCNI: true
```

2. Create the cluster and install Cilium:
```
kind create cluster --name goat --config kind-config.yaml

cilium install --version 1.16.0 \
  --set hubble.relay.enabled=true \
  --set hubble.ui.enabled=true

cilium status --wait
```

## Existing Cilium cluster
```
cilium hubble enable --ui
```

## Open the UI
```
cilium hubble ui
```
This opens a browser showing the live service map. Filter by namespace
`kubernetes-goat` to watch traffic between vulnerable-web, metadata-service,
and anything you exec into.

## Cleanup
```
cilium hubble disable
```
