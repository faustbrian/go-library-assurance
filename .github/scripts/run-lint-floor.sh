#!/usr/bin/env bash
# Run the canonical Golib lint floor on one module without adopting the golib
# contract. The floor policy and the glippy version come from a pinned
# go-library-tools checkout, so this job runs exactly what `golib check` runs
# and cannot weaken it. The module keeps the shrink-only .glippy-baseline.json
# that the policy names.
set -euo pipefail

tooling="${1:?usage: run-lint-floor.sh <go-library-tools checkout> <module directory>}"
module_directory="${2:?usage: run-lint-floor.sh <go-library-tools checkout> <module directory>}"
policy="${tooling}/internal/gates/policy/glippy-floor.toml"

glippy_version="$(sed -nE 's/^[[:space:]]*glippyVersion[[:space:]]*=[[:space:]]*"(v[^"]+)".*/\1/p' \
  "${tooling}/internal/gates/lint_floor.go" | head -n 1)"
if [ -z "${glippy_version}" ] || [ ! -f "${policy}" ]; then
  echo "lint floor: ${tooling} does not hold the glippy floor policy" >&2
  exit 1
fi
if [ ! -f "${module_directory}/.glippy-baseline.json" ]; then
  echo "lint floor: ${module_directory}/.glippy-baseline.json is missing" >&2
  exit 1
fi

task="$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/assurance-lint-floor.XXXXXX")"
trap 'rm -rf "${task}"' EXIT
mkdir "${task}/build"
cp "${policy}" "${task}/glippy-floor.toml"
printf 'module golib.invalid/glippy-build\n\ngo 1.27.0\n\nrequire github.com/faustbrian/glippy %s\n' \
  "${glippy_version}" >"${task}/build/go.mod"
(cd "${task}/build" && GOWORK=off GOFLAGS= go build -mod=mod -o "${task}/glippy" github.com/faustbrian/glippy/cmd/glippy)

cd "${module_directory}"
GOWORK=off go mod download
GOWORK=off "${task}/glippy" lint --config="${task}/glippy-floor.toml" --reporter=text --color=never ./...
