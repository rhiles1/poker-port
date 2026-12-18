# Pokerport operations

[Pokerport](https://poker.robhiles.com) runs as one non-root .NET container on the same EC2 host as Chatport in us-east-2. The existing Cloudflare tunnel routes the poker hostname to loopback port 8081. Chatport uses 8080. Keep the hostname rules ahead of the fallback and leave the firewall closed to incoming traffic.

## Releases

Pushes to main and manual runs on main run tests and then deploy. A release replaces the process, so active rooms and votes expire. Schedule updates between sessions.

GitHub Actions assumes the PokerportDelivery role with OIDC. The trust condition pins the repository and main branch. POKERPORT_ROLE and POKERPORT_INSTANCE are repository variables. The job pushes a private, immutable commit tag to the pokerport ECR repository. The host has a separate PokerportImagePull policy. No credentials or host files are mounted in the app.

Systems Manager runs the PokerportDeploy command on the host. Its Digest parameter must match `^sha256:[0-9a-f]{64}$`. The command runs [release.sh](release.sh) with that digest as its only argument. The document is administrator-managed. Changes to this script need a separately reviewed document version before they will take effect.

## Verify and recover

1. Check the GitHub Actions deployment log for the image digest and Systems Manager command ID. Inspect the command invocation in us-east-2 if the release fails.
2. Check that [/healthz](https://poker.robhiles.com/healthz) returns `ok` and that the home page loads. Create a room in one browser and join from a private window using the invite link. Confirm WebSocket connections to `/hubs/poker`, vote in both windows, then reveal the results.
3. A failed startup restores the previous container when one exists. To revert a later regression, run PokerportDeploy against the same instance with the last known good digest from ECR. Revert the corresponding change on main before deploying again. Room state does not survive rollback.

For a local smoke test, run these commands from the repository root.

```sh
docker build -t pokerport:local .
docker run --rm -p 127.0.0.1:18081:8080 --read-only --tmpfs /tmp --cap-drop ALL --memory 256m pokerport:local
```
