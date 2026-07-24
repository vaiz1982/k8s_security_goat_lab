# Scenarios

| # | Scenario | Component | Category | Difficulty |
|---|---|---|---|---|
| 1 | SQL injection login bypass | vulnerable-web | Application (OWASP Top 10) | Beginner |
| 2 | Hardcoded secret in source/image | vulnerable-web | Secrets management | Beginner |
| 3 | Debug endpoint leaking env vars | vulnerable-web | Information disclosure | Beginner |
| 4 | SSRF to cloud metadata endpoint | metadata-service | Cloud/K8s attack surface | Intermediate |
| 5 | Overly permissive RBAC (cluster-admin binding) | insecure-rbac.yaml | K8s RBAC | Intermediate |
| 6 | Privileged pod + hostPath mount (node escape) | vulnerable-web-deployment.yaml | Container escape | Advanced |
| 7 | No NetworkPolicy (flat network) | whole namespace | Network segmentation | Intermediate |
| 8 | L7-aware policy with Cilium — and its limits (loopback SSRF) | cilium/ | Network segmentation, eBPF | Advanced |

Flags are embedded in each vulnerable service's responses once exploited
successfully. Full walkthroughs live in `docker/<service>/SOLUTIONS.md`.
