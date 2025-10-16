# Ingress API Deployment Examples

This repository provides example Kubernetes manifests that demonstrate using the Kubernetes Ingress API as the entrypoint to a cluster. Each example deploys a simple NGINX “Hello world” app (`nginxdemos/hello`) and exposes it via Ingress. A Makefile is provided to deploy, test, and clean up the examples.

Contents:
- Basic Ingress (HTTP, single route, no TLS)
- Ingress with TLS enabled (HTTPS, single route)
- Ingress with TLS and multiple routes, plus a routing condition (header-based canary)

## Prerequisites

- A Kubernetes cluster (kind, k3d, minikube, GKE, EKS, AKS, etc.)
- `kubectl` configured to point at your cluster
- An Ingress controller installed and reachable
  - These examples default to `ingressClassName: nginx`. If your controller uses a different class name, adjust the manifests accordingly.
  - For nginx ingress:
    - Minikube: `minikube addons enable ingress`
    - Helm (example): `helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx && helm install ingress-nginx ingress-nginx/ingress-nginx -n ingress-nginx --create-namespace`
- `openssl` and `curl` (used by the Makefile)
- Hostname resolution to your ingress endpoint
  - The manifests use `*.127.0.0.1.nip.io` hostnames which resolve to 127.0.0.1. Ensure your ingress endpoint is accessible at localhost:80/443 (or change the hosts to match your setup).

Tip: If your ingress is exposed via a LoadBalancer/NodePort with a different IP, change the `spec.rules.host` values in the manifests to match that IP using nip.io (e.g., `basic.<your-ip>.nip.io`), or add local DNS entries.

## Quickstart

Run `make help` to see available commands.

Examples include:
- Basic: `make deploy-basic`, `make test-basic`, `make undeploy-basic`
- TLS: `make deploy-tls`, `make test-tls`, `make undeploy-tls`
- Multi-route + canary: `make deploy-multi`, `make test-multi-v1`, `make test-multi-v2path`, `make test-multi-canary`, `make undeploy-multi`

Cleanup utilities:
- Remove generated certs: `make clean-certs`
- Delete TLS secrets: `make delete-secrets`
- Clean everything: `make clean`

## Examples

### 1) Basic Ingress (HTTP, single route, no TLS)
- Manifest: `examples/basic/manifest.yaml`
- Namespace: `ingress-basic-example`
- Host: `basic.127.0.0.1.nip.io`
- Route: `/` -> Service `hello` (port 80), backed by Deployment `hello`

Commands:
```sh
# Deploy
make deploy-basic

# Test (shows top of HTML response from nginxdemos/hello)
make test-basic
# Equivalent:
# curl -sS http://basic.127.0.0.1.nip.io/ | head -n 10

# Undeploy
make undeploy-basic
```

### 2) Ingress with TLS enabled (HTTPS, single route)
- Manifest: `examples/tls/manifest.yaml`
- Namespace: `ingress-tls-example`
- Host: `tls.127.0.0.1.nip.io`
- TLS Secret: `hello-tls` (auto-created via Makefile using self-signed cert)
- Route: `/` -> Service `hello` (port 80), backed by Deployment `hello`

Commands:
```sh
# Deploy (generates self-signed cert, creates TLS secret, applies manifest)
make deploy-tls

# Test (use -k to ignore self-signed cert)
make test-tls
# Equivalent:
# curl -ksS https://tls.127.0.0.1.nip.io/ | head -n 10

# Undeploy (deletes manifest and TLS secret)
make undeploy-tls
```

Artifacts:
- Cert/key generated under `certs/tls/tls.crt` and `certs/tls/tls.key`
- TLS secret created in namespace `ingress-tls-example` named `hello-tls`

### 3) Ingress with TLS and multiple routes + routing condition (canary)
- Manifest: `examples/multi/manifest.yaml`
- Namespace: `ingress-multi-example`
- Host: `multi.127.0.0.1.nip.io`
- TLS Secret: `hello-multi-tls` (auto-created via Makefile)
- Deployments/Services:
  - `hello-v1` (service `hello-v1`)
  - `hello-v2` (service `hello-v2`)
- Primary Ingress (TLS):
  - `/` -> `hello-v1`
  - `/v2` -> `hello-v2`
- Canary Ingress (header-based condition using nginx annotations):
  - When the request includes header `X-Use-V2: true`, route `/` to `hello-v2` instead of `hello-v1`.

Commands:
```sh
# Deploy (generates cert, creates TLS secret, applies manifests)
make deploy-multi

# Test default route to v1
make test-multi-v1
# Equivalent:
# curl -ksS https://multi.127.0.0.1.nip.io/ | head -n 10

# Test path-based route to v2
make test-multi-v2path
# Equivalent:
# curl -ksS https://multi.127.0.0.1.nip.io/v2 | head -n 10

# Test header-based canary to v2 on "/"
make test-multi-canary
# Equivalent:
# curl -ksS -H "X-Use-V2: true" https://multi.127.0.0.1.nip.io/ | head -n 10

# Undeploy
make undeploy-multi
```

Note:
- The canary behavior relies on nginx ingress annotations:
  - `nginx.ingress.kubernetes.io/canary: "true"`
  - `nginx.ingress.kubernetes.io/canary-by-header: "X-Use-V2"`
  - `nginx.ingress.kubernetes.io/canary-by-header-value: "true"`
- If you use a different controller, adjust the class name and any controller-specific routing configuration.

## Customization

- Ingress class:
  - Change `spec.ingressClassName` in manifests if your controller does not use `nginx`.
- Hosts:
  - Update `spec.rules.host` values to match your ingress IP/DNS. The examples use `*.127.0.0.1.nip.io` for convenience.
- TLS:
  - Secret names are referenced by the manifests and created by the Makefile. If you change names, update both the manifests and Makefile targets.
- Scaling:
  - Adjust `spec.replicas` in the Deployments as desired.

## Troubleshooting

- Verify your Ingress controller is installed and ready:
  ```sh
  kubectl get pods -n ingress-nginx
  kubectl get ingress -A
  make print-ingresses
  ```
- If requests don’t reach the controller at localhost:
  - Ensure your controller is exposed on ports 80/443 of the host, or update hosts to match your controller’s external IP/DNS.
- For TLS tests with self-signed certs, use `curl -k` as shown.

## References

- Kubernetes Ingress: https://kubernetes.io/docs/concepts/services-networking/ingress/
- NGINX Ingress Controller annotations: https://kubernetes.github.io/ingress-nginx/user-guide/nginx-configuration/annotations/
- Canary annotations: https://kubernetes.github.io/ingress-nginx/user-guide/nginx-configuration/annotations/#canary
