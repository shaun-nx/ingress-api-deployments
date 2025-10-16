# Simple Makefile to deploy, undeploy, and test example Ingress API deployments
# Requires: kubectl, openssl, curl
# Optional: ingress-nginx installed (ingressClassName: nginx)

SHELL := /bin/sh

KUBECTL ?= kubectl
OPENSSL ?= openssl
CURL ?= curl

CERTS_DIR := certs

.PHONY: help all \
	deploy-basic undeploy-basic test-basic \
	tls-secret deploy-tls undeploy-tls test-tls \
	multi-secret deploy-multi undeploy-multi test-multi-v1 test-multi-v2path test-multi-canary \
	print-ingresses clean-certs delete-secrets clean

all: help

help:
	@echo "Example Ingress API deployments"
	@echo ""
	@echo "Basic (HTTP, no TLS):"
	@echo "  make deploy-basic        # Apply manifests"
	@echo "  make test-basic          # Curl http://basic.127.0.0.1.nip.io/"
	@echo "  make undeploy-basic      # Delete manifests"
	@echo ""
	@echo "TLS (HTTPS, single route):"
	@echo "  make deploy-tls          # Generate cert, create secret, apply manifests"
	@echo "  make test-tls            # Curl https://tls.127.0.0.1.nip.io/ (insecure)"
	@echo "  make undeploy-tls        # Delete manifests and TLS secret"
	@echo ""
	@echo "Multi (HTTPS, multiple routes + header-based canary):"
	@echo "  make deploy-multi        # Generate cert, create secret, apply manifests"
	@echo "  make test-multi-v1       # Curl https://multi.127.0.0.1.nip.io/"
	@echo "  make test-multi-v2path   # Curl https://multi.127.0.0.1.nip.io/v2"
	@echo "  make test-multi-canary   # Curl with X-Use-V2: true header to '/'"
	@echo "  make undeploy-multi      # Delete manifests and TLS secret"
	@echo ""
	@echo "Utilities:"
	@echo "  make print-ingresses     # Show all ingresses"
	@echo "  make clean-certs         # Remove generated cert files"
	@echo "  make delete-secrets      # Delete TLS secrets only"
	@echo ""
	@echo "Note: Ensure an Ingress controller is installed (e.g., ingress-nginx) and listening on your host ports."
	@echo "      The manifests use ingressClassName=nginx. Change if your controller uses a different class name."

# -------------------------------
# Basic example (HTTP, no TLS)
# -------------------------------
deploy-basic:
	$(KUBECTL) apply -f examples/basic/manifest.yaml

undeploy-basic:
	-$(KUBECTL) delete -f examples/basic/manifest.yaml --ignore-not-found=true

test-basic:
	$(CURL) -sS http://basic.127.0.0.1.nip.io/ | head -n 10

# -------------------------------
# TLS example (HTTPS, single route)
# -------------------------------
tls-secret:
	@mkdir -p $(CERTS_DIR)/tls
	$(OPENSSL) req -x509 -nodes -newkey rsa:2048 \
		-keyout $(CERTS_DIR)/tls/tls.key \
		-out $(CERTS_DIR)/tls/tls.crt \
		-days 365 \
		-subj "/CN=tls.127.0.0.1.nip.io/O=Example"
	# Ensure namespace exists
	$(KUBECTL) create namespace ingress-tls-example --dry-run=client -o yaml | $(KUBECTL) apply -f -
	# Create or update the TLS secret
	$(KUBECTL) -n ingress-tls-example create secret tls hello-tls \
		--cert=$(CERTS_DIR)/tls/tls.crt --key=$(CERTS_DIR)/tls/tls.key \
		--dry-run=client -o yaml | $(KUBECTL) apply -f -

deploy-tls: tls-secret
	$(KUBECTL) apply -f examples/tls/manifest.yaml

undeploy-tls:
	-$(KUBECTL) delete -f examples/tls/manifest.yaml --ignore-not-found=true
	-$(KUBECTL) -n ingress-tls-example delete secret hello-tls --ignore-not-found=true

test-tls:
	$(CURL) -ksS https://tls.127.0.0.1.nip.io/ | head -n 10

# -------------------------------
# Multi example (HTTPS, multiple routes + header-based canary)
# -------------------------------
multi-secret:
	@mkdir -p $(CERTS_DIR)/multi
	$(OPENSSL) req -x509 -nodes -newkey rsa:2048 \
		-keyout $(CERTS_DIR)/multi/tls.key \
		-out $(CERTS_DIR)/multi/tls.crt \
		-days 365 \
		-subj "/CN=multi.127.0.0.1.nip.io/O=Example"
	# Ensure namespace exists
	$(KUBECTL) create namespace ingress-multi-example --dry-run=client -o yaml | $(KUBECTL) apply -f -
	# Create or update the TLS secret
	$(KUBECTL) -n ingress-multi-example create secret tls hello-multi-tls \
		--cert=$(CERTS_DIR)/multi/tls.crt --key=$(CERTS_DIR)/multi/tls.key \
		--dry-run=client -o yaml | $(KUBECTL) apply -f -

deploy-multi: multi-secret
	$(KUBECTL) apply -f examples/multi/manifest.yaml

undeploy-multi:
	-$(KUBECTL) delete -f examples/multi/manifest.yaml --ignore-not-found=true
	-$(KUBECTL) -n ingress-multi-example delete secret hello-multi-tls --ignore-not-found=true

test-multi-v1:
	$(CURL) -ksS https://multi.127.0.0.1.nip.io/ | head -n 10

test-multi-v2path:
	$(CURL) -ksS https://multi.127.0.0.1.nip.io/v2 | head -n 10

test-multi-canary:
	$(CURL) -ksS -H "X-Use-V2: true" https://multi.127.0.0.1.nip.io/ | head -n 10

# -------------------------------
# Utilities
# -------------------------------
print-ingresses:
	$(KUBECTL) get ingress -A

clean-certs:
	- rm -rf $(CERTS_DIR)

delete-secrets:
	-$(KUBECTL) -n ingress-tls-example delete secret hello-tls --ignore-not-found=true
	-$(KUBECTL) -n ingress-multi-example delete secret hello-multi-tls --ignore-not-found=true

clean: undeploy-basic undeploy-tls undeploy-multi clean-certs delete-secrets
	@echo "Cleaned all examples and cert artifacts."
