#!/usr/bin/env bash
# Run glippy on one module with the repository's .glippy.toml and the glippy
# version pinned in tools/go.mod. The module keeps the shrink-only
# .glippy-baseline.json of accepted existing findings.
set -euo pipefail

module_directory="${1:?usage: run-lint.sh <module directory>}"
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
if [ ! -f "${root}/${module_directory}/.glippy-baseline.json" ]; then
  echo "lint: ${module_directory}/.glippy-baseline.json is missing" >&2
  exit 1
fi

cd "${root}/${module_directory}"
# glippy loads packages offline, so download the module's dependencies first.
GOWORK=off go list -deps -test ./... >/dev/null
GOWORK=off go tool -modfile="${root}/tools/go.mod" glippy lint \
  --config="${root}/.glippy.toml" --reporter=text --color=never ./...
