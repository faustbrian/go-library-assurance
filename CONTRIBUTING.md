# Contributing

Use Python 3.9 or newer and Go 1.27.2. This checkout is standalone: no sibling
checkout, ecosystem goal ledger or source-built Tools CLI is required.

## Selection and bootstrap

```sh
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s .github/scripts -p 'test_*.py'
```

Only `scenarios/compatibility-consumer/selection.json` records current
selection; update it deliberately with reviewed public versions and exact
source revisions, and keep `go.mod` direct requirements and the import
inventory in `consumer_test.go` consistent with it by hand. No generator or
catalog check enforces that consistency any more; review and the composition
tests do. Preserve historical verification identities. Changes to
requirements/imports still need normal Go dependency consistency and
composition qualification; no Tools release or library pin migration follows
merely from editing this harness.

## Go scenarios

Ordinary Go commands work inside the scenario module:

```sh
cd scenarios/compatibility-consumer
go test ./...
```

For agent or bounded qualification work, use private caches and authenticated
public dependencies instead of ambient workspaces/caches:

```sh
bash <<'SH'
set -euo pipefail
task="$(mktemp -d "${TMPDIR:-/tmp}/golib-assurance-local.XXXXXX")"
cleanup() {
  local status=$?
  trap - EXIT
  chmod -R u+w "$task" || status=1
  find "$task" -depth -delete || status=1
  exit "$status"
}
trap cleanup EXIT
mkdir -p "$task/cache" "$task/mod" "$task/tmp"
export GOCACHE="$task/cache" GOMODCACHE="$task/mod" GOTMPDIR="$task/tmp"
export GOENV=off GOWORK=off GOTOOLCHAIN=local GOMAXPROCS=2 GOFLAGS=-p=1
export GOPROXY=https://proxy.golang.org GOSUMDB=sum.golang.org
export GOPRIVATE='' GONOPROXY='' GONOSUMDB=''
cd scenarios/compatibility-consumer
go test -mod=readonly -count=1 -timeout=20m ./...
SH
```

This module preserves compilation/import coverage and the existing eleven
composition test files; no new mutation/fuzz campaign or blanket race gate is
introduced. Native platform qualification remains Darwin arm64, Linux amd64
and Linux arm64 with fail-closed results and owned resource cleanup. A local
pass covers only the executed platform and tests, not that complete matrix.

PR and main CI select only changed independent scenario files. Dependency,
selection, toolchain, workflow and adapter changes select the complete matrix;
manual dispatch explicitly selects full qualification. Unrelated prose does
not rebuild compositions. Cheap selection/refusal checks and changed-content
secret scanning still run. The scanner is the same standard Gitleaks v8.30.1
used by Tools, fetched as an exact SHA256-pinned release binary rather than
compiled for every change. Required refuses failed, cancelled or missing
applicable work. Scenario selection and execution use this repository's
`.github/scripts/select-compatibility-consumer.py` and
`.github/scripts/run-compatibility-consumer.sh`; CI checks out no other
repository.

Lint is always mandatory. Its CI job runs `.github/scripts/run-lint.sh`, which
runs glippy, pinned in `tools/go.mod`, with the repository's `.glippy.toml` and
fails on any finding the scenario module's `.glippy-baseline.json` does not
cover. Run it locally with
`bash .github/scripts/run-lint.sh scenarios/compatibility-consumer`; suppress a
reviewed finding inline with `//glippy:ignore <rule> <reason>`. The repository
root has no Go module, so run other pinned tools from `tools/`, for example
`(cd tools && GOWORK=off go tool gitleaks git --redact --no-banner ..)`.

The scenario module is not released or imported by ordinary libraries.
Library-local test/security/release obligations remain with their owners;
Tools retains generic verification and historical catalog/security authority.

### Declared minimum compiler

CI's optional `minimum_compiler` manual-dispatch input defaults to false. When
selected, all three native platforms also use exact Go 1.27.0 to test the entire
current selected public module, including its import inventory and composition
contracts. Required rejects failed, cancelled, skipped or missing selected
minimum-compiler work; when unselected, that work must remain skipped. The
ordinary Go 1.27.2 qualification is unchanged.

This bounded scenario uses direct Go commands rather than the shared Tools
runner, whose current qualification contract requires Go 1.27.2 and tidies a
disposable copy. Minimum-compiler qualification instead disables automatic
toolchain/workspace selection, requires public authenticated module resolution,
rejects replacements and runs readonly tests with private cleaned caches. It
checks the declared 1.27.0 floor and unchanged checked-in `go.mod`/`go.sum`; it
does not tidy, repin or raise the floor to obtain a pass. Failures remain evidence
against that selected compiler/platform claim. It does not qualify every patch
compiler or a separately minimized dependency graph.

## Dependency maintenance

The single [Dependabot configuration](.github/dependabot.yml) updates actions and
only indirect scenario modules. Direct updates must change `selection.json`
alongside the direct `go.mod` requirements and imports; a go.mod-only
direct bump is intentionally rejected. Review versions, source identity,
retractions and module provenance before accepting either kind of update.

The separate scheduled/manual [advisory monitor](.github/workflows/advisories.yml)
refreshes the selected Go graph against current advisories without running
compositions. Its shell boundary is covered by process-double tests (not live
Go vulnerability evidence):

```sh
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s .github/scripts -p 'test_*.py'
actionlint
```

See [SECURITY.md](SECURITY.md) for scanner ownership, inventory sources and
compromise response. This harness remains non-releasable; these maintenance
changes do not require module tags, changelogs or downstream library repins.
