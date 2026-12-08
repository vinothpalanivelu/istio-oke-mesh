# Postmortem: planned bad-canary chaos test

**Type:** planned fault injection (not a production incident). Blameless format.
**Date:** 2026-12-08. **Times are UTC.**

## Summary
A 50% HTTP 503 abort fault was injected on `helloworld` in `gitops-demo` to test the SLO burn-rate alerts. The fast-burn alert fired 3.7 minutes after injection and resolved about 6.5 minutes after the fault was removed. The slow-burn alert stayed pending after recovery, as designed.

## Impact
Synthetic traffic only. About half of the load generator's requests received 503 for roughly 7 minutes.

## Timeline
| Time | Event |
| --- | --- |
| 17:04:36 | Fault applied: `chaos/bad-canary-fault.yaml`. 5m error ratio 0 |
| 17:06:12 | Both burn alerts pending; ratio 0.17 |
| 17:08:20 | `HelloworldErrorBudgetFastBurn` firing; ratio 0.37 |
| 17:09:56 | Ratio peaks at 0.51, matching the 50% injected |
| ~17:11:50 | Fault removed with `kubectl delete -f` |
| 17:17:19 | 5m error ratio back to 0 |
| 17:18:23 | FastBurn resolved |
| 17:19:59 | SlowBurn still pending (its 30m window still holds the burst) |

## Detection
The alert fired without human action. Detection time from fault start to firing: 3.7 minutes (about 1.5 minutes to pending, then the 2-minute `for` period).

## Root cause
The injected fault. There was no unplanned cause.

## What went well
- The measured error ratio matched the injected 50%, which validates the SLI definition.
- The fast alert resolved on its own once the 5m window cleared.
- The fault lived outside `mesh-config/`, so ArgoCD did not fight the cleanup.

## What to improve
- No Alertmanager is installed, so the page was visible only in Prometheus. Route alerts to a real receiver.
- The slow-burn alert outlasts an incident by up to 30 minutes. Document this so on-call does not treat it as a second incident.
- The first prediction (all alerts clear after 5 minutes) was wrong about the slow alert; the runbook now states the correct behaviour.

## Action items
| Action | Owner |
| --- | --- |
| Install Alertmanager and route severity=page | Platform |
| Add a Grafana panel for the error-budget burn rate | Platform |
| Install metrics-server so resource comparisons use measured data | Platform |
