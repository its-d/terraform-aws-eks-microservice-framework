# Copyright 2025 Darian Lee
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

# Terraform commands are deliberately thin; deployment remains an operator action.
.ONESHELL:
SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
TFVARS ?= terraform.tfvars
BACKEND ?= backend.hcl
TF ?= terraform

_guard_tfvars:
	@test -f "$(TFVARS)" || { echo "Missing $(TFVARS); copy and edit terraform.tfvars.example." >&2; exit 1; }
_guard_backend:
	@test -f "$(BACKEND)" || { echo "Missing $(BACKEND); copy and edit backend.hcl.example." >&2; exit 1; }

init: _guard_backend
	@"$(TF)" init -input=false -reconfigure -lockfile=readonly -backend-config="$(BACKEND)"
init-test:
	@"$(TF)" init -backend=false -input=false -lockfile=readonly
plan: _guard_tfvars
	@"$(TF)" plan -input=false -var-file="$(TFVARS)" -out=plan.tfplan
apply:
	@"$(TF)" apply plan.tfplan
destroy-plan: _guard_tfvars
	@"$(TF)" plan -destroy -input=false -var-file="$(TFVARS)" -out=destroy.tfplan
destroy: _guard_tfvars
	@"$(TF)" destroy -var-file="$(TFVARS)" -lock-timeout=5m
# Compatibility name: recovery is no longer executed automatically.
destroy-retry:
	@echo "Automatic force cleanup is disabled. See docs/recovery.md before deliberate recovery." >&2
	@exit 2

confirm-ip:
	@IP="$$(curl --fail --silent --show-error https://checkip.amazonaws.com)"; \
	 echo "Set public_access_cidrs = [\"$$IP/32\"] in $(TFVARS). This target does not edit files."
outputs:
	@"$(TF)" output
grafana-url:
	@echo "Default access: kubectl -n monitoring port-forward svc/grafana 3000:80"
	@echo "Then open http://127.0.0.1:3000. Public ingress is explicit and requires HTTPS."
validate:
	@"$(TF)" validate
fmt:
	@"$(TF)" fmt -recursive
fmt-check:
	@"$(TF)" fmt -check -recursive -diff
test:
	@TF="$(TF)" bash scripts/test-terraform.sh
test-chart:
	@TF="$(TF)" python3 scripts/check-grafana-chart.py
test-scripts:
	@python3 -m unittest discover -s tests -p 'test_*.py' -v
security:
	@checkov -d . --framework terraform github_actions --skip-download --skip-results-upload --download-external-modules false --skip-path '\.terraform' --quiet
	@gitleaks git . --redact=100 --no-banner
lint:
	@pre-commit run --all-files
clean:
	@rm -rf .terraform plan.tfplan destroy.tfplan
help:
	@echo "Setup: init, init-test; review: fmt-check, validate, test, test-scripts, security"
	@echo "Operate deliberately: plan, apply, destroy-plan, destroy"
	@echo "Utilities: confirm-ip, outputs, grafana-url, fmt, lint, clean"
.PHONY: _guard_tfvars _guard_backend init init-test plan apply destroy-plan destroy destroy-retry confirm-ip outputs grafana-url validate fmt fmt-check test test-scripts test-chart security lint clean help
.DEFAULT_GOAL := help
