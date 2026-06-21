# Contributing to KCDM

## Dev Environment Setup

Most vendored libraries are not tracked in git. After cloning, download them:

```bash
just libs
# or: bash tools/setup-libs.sh
```

This downloads Ace3, LibDeflate, LibSerialize, and related libs into
`addon/Libs/`. The following three files are intentionally
kept in git and are **not** modified by the setup script:

| File | Reason |
|------|--------|
| `Libs/AceConfig-3.0/AceConfigDialog-3.0/AceConfigDialog-3.0.lua` | Carries a KCDM patch (`shouldSkipKCDMAutoReopen`) that suppresses full panel rebuilds on toggle/select changes. Do not overwrite without re-applying the patch. |
| `Libs/LibSharedMedia-3.0/LibSharedMedia-3.0.lua` | No reliable public GitHub mirror. |
| `Libs/LibCustomGlow-1.0.lua` | No reliable public GitHub mirror. |

## Running Tests

```bash
just test          # full test suite (busted unit tests)
just unit          # busted only
just lint          # luacheck
just toc           # TOC validation
```

## Building a Release Package

```bash
just package       # produces dist/KCDM-<version>.zip
```

## Workflow Summary

```
git clone <repo>
just libs          # download vendored libs
just test          # verify everything works
```

## Updating Libs

To update a downloaded lib to a newer version:

```bash
just libs-force    # re-downloads all downloadable libs
```

To update `AceConfigDialog-3.0.lua` from upstream:
1. Download the new file from [Stanzilla/Ace3](https://github.com/Stanzilla/Ace3)
2. Re-apply the KCDM patch (search for `shouldSkipKCDMAutoReopen` in the current file)
3. Commit the patched version

## Code Style

- Lua files pass `luacheck` with 0 warnings (`just lint`)
- New WoW API globals require a `-- luacheck: globals` directive
- Secret value rules: see `AGENTS.md` and `docs/SECRET_VALUES_GUIDE.md`
