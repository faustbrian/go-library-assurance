#!/usr/bin/env bash
# Run the canonical Golib lint floor on one module without adopting the golib
# contract. The floor policy, the glippy version, the build toolchain and the
# extra x/tools requirement all come from a pinned go-library-tools checkout,
# so this job builds and runs the floor the way `golib check` does and cannot
# weaken it. The module keeps the shrink-only .glippy-baseline.json
# that the policy names.
set -euo pipefail

tooling="${1:?usage: run-lint-floor.sh <go-library-tools checkout> <module directory>}"
module_directory="${2:?usage: run-lint-floor.sh <go-library-tools checkout> <module directory>}"
policy="${tooling}/internal/gates/policy/glippy-floor.toml"

pinned() {
  # Print the first capture of an extended regular expression from a Tools file.
  sed -nE "s|$1|\1|p" "${tooling}/$2" | head -n 1
}
glippy_version="$(pinned '^[[:space:]]*glippyVersion[[:space:]]*=[[:space:]]*"(v[^"]+)".*' internal/gates/lint_floor.go)"
build_toolchain="$(pinned '.*"GOTOOLCHAIN": "(go[0-9.]+)".*' internal/gates/compiler_tools.go)"
tools_version="$(pinned '.*golang\.org/x/tools (v[0-9][^\\ ]*)\\n.*' internal/gates/compiler_tools.go)"
if [ -z "${glippy_version}" ] || [ -z "${build_toolchain}" ] || [ -z "${tools_version}" ] || [ ! -f "${policy}" ]; then
  echo "lint floor: ${tooling} does not hold the pinned glippy floor build" >&2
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
printf 'module golib.invalid/glippy-build\n\ngo 1.27.0\n\nrequire (\n\tgithub.com/faustbrian/glippy %s\n\tgolang.org/x/tools %s\n)\n' \
  "${glippy_version}" "${tools_version}" >"${task}/build/go.mod"
(cd "${task}/build" && GOWORK=off GOFLAGS= GOTOOLCHAIN="${build_toolchain}" \
  go build -mod=mod -o "${task}/glippy" github.com/faustbrian/glippy/cmd/glippy)

cd "${module_directory}"
GOWORK=off go mod download
GOWORK=off "${task}/glippy" lint --config="${task}/glippy-floor.toml" --reporter=text --color=never ./...
