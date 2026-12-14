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

"""Render the actual mocked Terraform Helm plans and validate Kubernetes schemas."""
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
EXPECTED = {"grafana_has_no_public_ingress_by_default": 0, "explicit_tls_ingress_plans": 1}


def main():
    terraform = os.environ.get("TF", "terraform")
    helm = os.environ.get("HELM", "helm")
    kubeconform = os.environ.get("KUBECONFORM", "kubeconform")
    plan = subprocess.run(
        [terraform, "test", "-filter=tests/grafana.tftest.hcl", "-json", "-verbose"],
        cwd=ROOT, capture_output=True, text=True, check=True,
    )
    seen = set()
    with tempfile.TemporaryDirectory(prefix="eks-chart-check-") as temporary:
        folder = Path(temporary)
        env = dict(os.environ)
        for key in ("HELM_CACHE_HOME", "HELM_CONFIG_HOME", "HELM_DATA_HOME"):
            path = folder / key.lower()
            path.mkdir()
            env[key] = str(path)
        rendered_files = []
        for line in plan.stdout.splitlines():
            event = json.loads(line)
            run = event.get("@testrun")
            if event.get("type") != "test_plan" or run not in EXPECTED:
                continue
            for resource in event["test_plan"]["resource_changes"]:
                if resource["address"] != "helm_release.grafana":
                    continue
                values = resource["change"]["after"]
                args = [helm, "template", "grafana", values["chart"], "--repo",
                        values["repository"], "--version", values["version"],
                        "--namespace", "monitoring"]
                for index, content in enumerate(values["values"]):
                    config = folder / f"{run}-{index}.values.yaml"
                    config.write_text(content)
                    args.extend(["-f", str(config)])
                for setting in values["set"] + values.get("set_sensitive", []):
                    args += ["--set", setting["name"] + "=" + setting["value"]]
                rendered = subprocess.run(args, env=env, capture_output=True,
                                          text=True, check=True)
                count = len(re.findall(r"^kind: Ingress$", rendered.stdout, re.MULTILINE))
                if count != EXPECTED[run]:
                    raise RuntimeError("Unexpected public ingress count for " + run)
                if count:
                    expected_cidrs = "203.0.113.10/32,198.51.100.0/24"
                    cidr_annotation = "alb.ingress.kubernetes.io/inbound-cidrs: "
                    if not any(line.strip().startswith(cidr_annotation) and
                               line.strip()[len(cidr_annotation):].strip("\"'") == expected_cidrs
                               for line in rendered.stdout.splitlines()):
                        raise RuntimeError("Grafana ingress source CIDRs changed during rendering")
                    if "cookie_secure = true" not in rendered.stdout:
                        raise RuntimeError("Grafana HTTPS configuration lacks secure cookies")
                target = folder / (run + ".yaml")
                target.write_text(rendered.stdout)
                rendered_files.append(str(target))
                seen.add(run)
        if seen != set(EXPECTED):
            raise RuntimeError("Expected both private and explicit HTTPS Terraform plans")
        subprocess.run([kubeconform, "-strict", "-summary", "-kubernetes-version",
                        "1.35.0", *rendered_files], check=True)
    print("Both mocked Terraform Grafana configurations render and validate.")


if __name__ == "__main__":
    main()
