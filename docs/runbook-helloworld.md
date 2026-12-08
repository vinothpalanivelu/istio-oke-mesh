# Runbook: helloworld availability

**Service:** `helloworld` in namespace `gitops-demo` on cluster `primary`.
**SLO:** 99.9% of requests succeed (client-side, 5xx counts as failure). Error budget: 0.1%.
**Metrics:** `sli:helloworld:error_ratio:rate5m` (also 30m, 1h, 6h) in the Istio addon Prometheus.

## Fast burn
Alert `HelloworldErrorBudgetFastBurn` (severity page): budget burning at 14.4x or faster over 1h and 5m.

1. Confirm the error ratio is real and current:
   `kubectl --context=primary -n istio-system exec deploy/prometheus -c prometheus-server -- wget -qO- 'http://localhost:9090/api/v1/query?query=sli:helloworld:error_ratio:rate5m'`
2. Look for a recent change. ArgoCD sync state: `kubectl --context=primary -n argocd get app gitops-demo`. Last commits: `git log --oneline -5`.
3. Look for injected faults or stray routing rules, which ArgoCD does not revert if they are outside `mesh-config/`:
   `kubectl --context=primary -n gitops-demo get virtualservice,destinationrule`
4. Check the workload: `kubectl --context=primary -n gitops-demo get pods` (want 2/2 Ready) and `kubectl --context=primary -n gitops-demo logs deploy/helloworld -c helloworld --tail=30`.
5. Check the control plane: `kubectl --context=primary -n istio-system get deploy istiod`. An istiod outage does not break running traffic but blocks new pods in injected namespaces.
6. Mitigate: delete the offending resource, or revert the commit and let ArgoCD sync (`kubectl --context=primary -n argocd annotate app gitops-demo argocd.argoproj.io/refresh=hard --overwrite`).
7. Verify: the 5m error ratio returns to 0 about 5 minutes after the fix, and the alert resolves a minute or two later.

## Slow burn
Alert `HelloworldErrorBudgetSlowBurn` (severity ticket): budget burning at 6x or faster over 6h and 30m.

1. Treat it as budget already spent. Check whether an incident explains it; if it ended, the alert clears when the 30m window drains (about 30 minutes).
2. If no incident explains it, look for a low, steady error source: one bad replica, a slow dependency, or retries hiding failures. Compare per-pod error rates in Grafana or Kiali.
3. Open a ticket with the 6h ratio and the suspected cause.

## Known failure modes
| Symptom | Likely cause | Check |
| --- | --- | --- |
| 403 from a legitimate caller | Caller identity missing from the AuthorizationPolicy | `istioctl analyze`, policy principals |
| 503 from the caller's proxy | No healthy upstream: pods not Ready | `kubectl describe pod`, probes |
| Connection reset (curl exit 56) | Caller has no sidecar and the namespace is STRICT | Namespace injection label |
| New pods rejected, running traffic fine | istiod down; injection webhook fails closed | `kubectl -n istio-system get deploy istiod` |
| ErrImagePull "ambiguous list" | Short image name on CRI-O nodes | Use a fully qualified, pinned image |
