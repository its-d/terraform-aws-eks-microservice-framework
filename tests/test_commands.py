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

"""Credential-free tests of command failure and non-mutating planning."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


class CommandTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="eks command tests ")
        self.addCleanup(self.temp.cleanup)
        self.folder = Path(self.temp.name)
        self.env = dict(os.environ)
        self.env["CALL_LOG"] = str(self.folder / "calls")

    def calls(self):
        log = self.folder / "calls"
        return log.read_text().splitlines() if log.exists() else []

    def fake_terraform(self):
        (self.folder / "scripts").mkdir()
        (self.folder / "tests").mkdir()
        shutil.copy2(ROOT / "Makefile", self.folder / "Makefile")
        shutil.copy2(ROOT / "scripts/test-terraform.sh", self.folder / "scripts")
        for suite in ("root", "grafana", "irsa"):
            (self.folder / "tests" / (suite + ".tftest.hcl")).write_text("# fixture\n")
        tool = self.folder / "fake terraform"
        tool.write_text('#!/bin/bash\nprintf "%s\\n" "$1" >> "$CALL_LOG"\n'
                        'if [ "$1" = test ]; then exit 42; fi\nexit 0\n')
        tool.chmod(0o755)
        return tool

    def test_make_propagates_terraform_test_failure(self):
        tool = self.fake_terraform()
        result = subprocess.run(["make", "test", "TF=" + str(tool)], cwd=self.folder,
                                env=self.env, capture_output=True, text=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.calls(), ["init", "test"])

    def test_missing_required_suite_fails_before_initialization(self):
        tool = self.fake_terraform()
        (self.folder / "tests/grafana.tftest.hcl").unlink()
        result = subprocess.run(["make", "test", "TF=" + str(tool)], cwd=self.folder,
                                env=self.env, capture_output=True, text=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Missing required Terraform suite", result.stderr)
        self.assertEqual(self.calls(), [])


    def test_plan_invokes_only_terraform_plan(self):
        tool = self.fake_terraform()
        (self.folder / "terraform.tfvars").write_text("# fixture\n")
        result = subprocess.run(["make", "plan", "TF=" + str(tool)], cwd=self.folder,
                                env=self.env, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.calls(), ["plan"])

    def test_destroy_retry_refuses_automatic_cleanup(self):
        tool = self.fake_terraform()
        result = subprocess.run(["make", "destroy-retry", "TF=" + str(tool)],
                                cwd=self.folder, env=self.env, capture_output=True, text=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Automatic force cleanup is disabled", result.stderr)
        self.assertEqual(self.calls(), [])


if __name__ == "__main__":
    unittest.main()
