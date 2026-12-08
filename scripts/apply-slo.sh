#!/usr/bin/env bash
# Push SLO rule files into the Istio addon Prometheus ConfigMap.
# Usage: scripts/apply-slo.sh [kube-context]   (run from the repo root)
set -euo pipefail
ctx="${1:-primary}"
python3 -c 'import yaml' 2>/dev/null || pip3 install --user -q pyyaml
python3 - "$ctx" <<'PY'
import json, subprocess, sys, yaml
ctx = sys.argv[1]
def sh(*a):
    return subprocess.check_output(a, text=True)
cm = json.loads(sh("kubectl", "--context", ctx, "-n", "istio-system", "get", "cm", "prometheus", "-o", "json"))
prom = yaml.safe_load(cm["data"]["prometheus.yml"])
rf = prom.get("rule_files") or []
for w in ("/etc/config/recording_rules.yml", "/etc/config/alerting_rules.yml"):
    if w not in rf:
        rf.append(w)
prom["rule_files"] = rf
patch = {"data": {
    "prometheus.yml": yaml.safe_dump(prom, sort_keys=False),
    "recording_rules.yml": open("slo/recording_rules.yml").read(),
    "alerting_rules.yml": open("slo/alerting_rules.yml").read(),
}}
subprocess.run(["kubectl", "--context", ctx, "-n", "istio-system", "patch", "cm", "prometheus",
                "--type", "merge", "-p", json.dumps(patch)], check=True)
print("patched; the reload sidecar applies it within ~1-2 minutes")
PY
