#!/usr/bin/env bash
# Validates the versioned Grafana Cloud (kubegit.grafana.net) config-as-code.
#
#   1. every .yaml/.yml file under monitoring/grafana-cloud/ parses cleanly
#   2. no Grafana Cloud API token (the "glc_" prefix) and no literal password
#      assignment is committed -- credentials belong in sys.env(...) lookups
#
# Usage: ./scripts/check-grafana-cloud.sh
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
config_dir="${repo_root}/monitoring/grafana-cloud"

if [[ ! -d "${config_dir}" ]]; then
  echo "FAIL: ${config_dir} does not exist" >&2
  exit 1
fi

shopt -s globstar nullglob
yaml_files=("${config_dir}"/**/*.yaml "${config_dir}"/**/*.yml)
shopt -u globstar nullglob

if [[ ${#yaml_files[@]} -eq 0 ]]; then
  echo "FAIL: no YAML files found under ${config_dir}" >&2
  exit 1
fi

have_pyyaml=false
if command -v python3 >/dev/null 2>&1 && python3 -c 'import yaml' >/dev/null 2>&1; then
  have_pyyaml=true
fi

bad=0

for file in "${yaml_files[@]}"; do
  rel="${file#"${repo_root}"/}"
  if [[ "${have_pyyaml}" == true ]]; then
    if python3 - "${file}" <<'PY'
import sys

import yaml

with open(sys.argv[1], encoding="utf-8") as handle:
    documents = list(yaml.safe_load_all(handle))
if not documents or all(document is None for document in documents):
    raise SystemExit("no YAML document found")
PY
    then
      echo "ok    valid YAML   ${rel}"
    else
      echo "FAIL  invalid YAML ${rel}" >&2
      bad=1
    fi
  else
    # Fallback without PyYAML: tabs are illegal for indentation and every file
    # here must contain at least one top-level mapping key.
    if grep -q "$(printf '\t')" "${file}"; then
      echo "FAIL  invalid YAML (tab character) ${rel}" >&2
      bad=1
    elif ! grep -qE '^[A-Za-z_][A-Za-z0-9_-]*:' "${file}"; then
      echo "FAIL  invalid YAML (no top-level key) ${rel}" >&2
      bad=1
    else
      echo "ok    valid YAML (basic syntax check) ${rel}"
    fi
  fi
done

# Guard 1: Grafana Cloud service-account tokens must never be committed.
token_hits="$(grep -rnE 'glc_[A-Za-z0-9]' "${config_dir}" 2>/dev/null || true)"
if [[ -n "${token_hits}" ]]; then
  echo "FAIL: hardcoded Grafana Cloud token found under monitoring/grafana-cloud/:" >&2
  echo "${token_hits}" >&2
  bad=1
fi

# Guard 2: literal credential assignments. Variable lookups (sys.env(...),
# shell expansions) are the only allowed form.
password_hits="$(
  grep -rniE '(password|passwd)[[:space:]]*[:=][[:space:]]*[^[:space:]]+' "${config_dir}" 2>/dev/null \
    | grep -vE 'sys\.env\(|\$\{|\$\(' || true
)"
if [[ -n "${password_hits}" ]]; then
  echo "FAIL: literal credential assigned under monitoring/grafana-cloud/ (use sys.env(...)):" >&2
  echo "${password_hits}" >&2
  bad=1
fi

if [[ "${bad}" -ne 0 ]]; then
  echo "grafana-cloud check FAILED" >&2
  exit 1
fi

echo "grafana-cloud check passed: ${#yaml_files[@]} YAML file(s) valid, no secrets found."
