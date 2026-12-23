# Authentication

Production deployments should authenticate Reducto requests and also restrict
network access to trusted services. The chart supports file-based bearer tokens
that can be rotated without restarting the HTTP pods.

## Recommended: existing Kubernetes Secret

Create a secret containing one API key per line:

```sh
kubectl -n reducto create secret generic reducto-auth-secret \
  --from-file=secret=./reducto-api-keys.txt
```

Then configure the shared customer values:

```yaml
auth:
  secretPath:
    enabled: true
    createSecret: false
    secretName: reducto-auth-secret
    mountPath: /etc/auth
    filename: secret
```

The chart mounts the file and configures `AUTH_SECRET_PATH`. Clients send a
matching token as `Authorization: Bearer <token>`.

Keep API-key material out of Git and Terraform state. Manage the Secret through
your normal secret-management workflow, such as External Secrets, Vault, or a
sealed-secret controller.

## Secret rotation

1. Add the new key as another line in the secret file.
2. Update the Kubernetes Secret.
3. Move clients to the new key.
4. Remove the old key after the rollout completes.

Kubernetes updates mounted Secret volumes eventually, and Reducto reloads the
file without requiring a deployment restart.

## Chart-created Secret

The chart can create the Secret with `auth.secretPath.createSecret: true` and an
`auth.secretPath.apiKey` value. This is convenient for a short-lived test but
places the key in Helm values and Terraform state when supplied through this
installer. Prefer an externally managed Secret for production.

## Disable authentication

Set the Terraform variable `disable_auth = true` only when the deployment is
fully network-isolated and an upstream gateway enforces access:

```hcl
module "reducto" {
  source       = "..."
  disable_auth = true
}
```

This injects `SKIP_AUTH=true` and bypasses the HTTP authentication middleware.
Do not use it for an internet-reachable ingress.

## Hosted or licensed configurations

Some customer deployments use Reducto-hosted onboarding or Replicated-managed
licensing. Those credentials and license artifacts are provided out of band.
Confirm the intended authentication mode with Reducto before relying on it in
place of the local Secret configuration.

## Debugging

If requests unexpectedly return 401:

1. Check `SKIP_AUTH` and `AUTH_SECRET_PATH` in the HTTP deployment.
2. Verify the configured Secret, key, mount path, and filename exist in the
   `reducto` namespace.
3. Confirm the client sends `Authorization: Bearer <token>` without extra
   whitespace.
4. Review the HTTP pod logs for the rejection reason.
