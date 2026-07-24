# metadata-service — Walkthrough & Fixes

## SSRF to internal metadata endpoint
The service fetches whatever URL you give it, server-side, with no
allow-list. This mirrors a very common real cloud/k8s vulnerability class.

Exploit:
```
curl "http://<host>:5001/fetch?url=http://localhost:5001/internal/latest/meta-data/iam/security-credentials"
```
The service, running inside the cluster, reaches the "metadata" endpoint on
your behalf and returns fake IAM-style credentials plus the flag. In a real
cloud environment this pattern is how attackers steal instance/pod IAM
credentials through an SSRF bug in an unrelated feature (e.g. an image
fetcher, webhook tester, or PDF renderer).

Fix:
- Allow-list outbound destinations, block link-local/internal ranges
  (169.254.0.0/16, RFC1918, cluster-internal DNS) at the app layer.
- Use IMDSv2 / metadata hop-limit protections at the cloud layer.
- Apply a NetworkPolicy denying egress from this pod to node/metadata IPs.
