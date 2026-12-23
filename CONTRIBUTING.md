# Contributing to Reducto on-prem

Thank you for contributing to the Reducto on-prem installer.

## How releases and PRs work

`reductoai/reducto-onprem` is published as signed release snapshots from Reducto's internal installer repository. When you open a PR here:

1. Maintainers review your PR and run full cloud validation internally.
2. Accepted changes are ported into our internal repository with full commit attribution (`Co-authored-by` / `Signed-off-by`) and ship in the next tagged release.
3. Once that release is published back to `reductoai/reducto-onprem`, this PR is closed with a link to the release tag.

## Developer Certificate of Origin (DCO)

Every commit must include a `Signed-off-by` line certifying that you have the right to submit the contribution under this repository's Apache 2.0 license:

```sh
git commit -s -m "fix(aws): ..."
```

## Local validation

```sh
make lint
make docs-build
```
