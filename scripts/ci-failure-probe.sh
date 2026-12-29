#!/usr/bin/env bash
set -euo pipefail
# Deliberate shellcheck failure to test .github/workflows/ci-failure-capture.yaml
unused_var="ci-failure-capture-probe"
echo $1
