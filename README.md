# Istio service mesh on OCI OKE

Two private OKE clusters in one VCN run a multi-primary, multi-network Istio mesh. The project covers
zero-trust mTLS and authorization, gateways, multi-cluster failover, ambient mode, GitOps with ArgoCD,
CI policy checks, and SLO-based alerting with chaos tests.

## What is here
| Path | Purpose |
| --- | --- |
| `mesh-config/gitops-demo/` | Mesh configuration and demo workloads, synced by ArgoCD |
| `argocd/` | ArgoCD Application definition |
| `golden-path/` | Helm chart that is secure by default (STRICT mTLS, deny-by-default authorization) |
| `clusters/` | IstioOperator install files |
| `slo/` | Prometheus recording rules and burn-rate alerts |
| `chaos/` | Fault-injection manifests, applied by hand and not synced |
| `scripts/` | Policy checks and the SLO apply script |
| `docs/` | Runbook and postmortem |
| `.github/workflows/mesh-ci.yaml` | CI: YAML syntax, policy checks, `istioctl analyze`, `promtool` |

## Verified results
- STRICT mTLS rejects a caller without a sidecar (curl exit 56); an in-mesh caller with the wrong identity gets 403.
- Calls from one cluster are answered by pods in both clusters, and fail over when the local pod is removed.
- Ambient mode runs pods without sidecars and the ztunnel log shows HBONE with SPIFFE identities.
- ArgoCD reverts manual drift and applies changes from Git.
- A 50% fault raises the fast-burn alert in under 4 minutes.

## Known open item
Waypoint-based HTTP routing in ambient mode did not take effect on this cluster (traffic bypassed the waypoint).

## Policy checks
`bash scripts/policy-check.sh mesh-config` rejects PERMISSIVE or DISABLE mTLS, wildcard principals and
namespaces without a mesh label.

## Architecture
```mermaid
flowchart LR
  GH["GitHub repo + mesh-ci"] --> ARGO
  subgraph VCN["One OCI VCN 10.0.0.0/16, shared root CA"]
    subgraph P["primary: OKE, sidecar mode, network1"]
      IP["istiod"]
      APPS1["gitops-demo, Bookinfo, helloworld v1"]
      ARGO["ArgoCD"]
      OBS["Prometheus, Grafana, Kiali, Jaeger, Loki"]
      EW1["east-west gateway :15443"]
    end
    subgraph S["secondary: OKE, ambient mode, network2"]
      IS["istiod"]
      APPS2["helloworld v2, ambient-demo"]
      ZT["istio-cni + ztunnel (HBONE)"]
      EW2["east-west gateway :15443"]
    end
  end
  EW1 <-->|"cross-network mTLS"| EW2
  IP -.->|"remote secret"| IS
  IS -.->|"remote secret"| IP
```

## Screenshots
![Kiali topology with mTLS](docs/img/kiali-topology.png)
![Grafana service dashboard](docs/img/grafana-mesh.png)
