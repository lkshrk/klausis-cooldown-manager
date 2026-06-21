set shell := ["bash", "-euo", "pipefail", "-c"]

default:
    @just --list

test:
    bash tools/test.sh

test-wowless:
    RUN_WOWLESS=true bash tools/test.sh

unit:
    busted tests/

lint:
    luacheck --config .luacheckrc addon

toc:
    python3 tools/check_toc.py addon/KCDM.toc

setup:
    bash tools/setup-libs.sh
    bash tools/update-wow-api.sh

libs:
    bash tools/setup-libs.sh

libs-force:
    bash tools/setup-libs.sh --force

release version:
    bash tools/release.sh {{version}}

sync:
    bash tools/sync.sh

sync-watch:
    bash tools/sync.sh --watch

wowless *args:
    bash tests/wowless/run-wowless.sh {{args}}
