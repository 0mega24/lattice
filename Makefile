SHELL := bash
.SHELLFLAGS := -euo pipefail -c
.ONESHELL:
.DEFAULT_GOAL := help
MAKEFLAGS += --warn-undefined-variables --no-builtin-rules

# Every build and test runs at low CPU and IO priority, so the desktop stays usable while
# worktrees build. LOWPRIO=0 turns it off (benchmarks).
LOWPRIO ?= 1
ifeq ($(LOWPRIO),1)
$(shell renice -n 19 -p $$PPID >/dev/null 2>&1; ionice -c 3 -p $$PPID >/dev/null 2>&1)
endif

QMLFORMAT ?= qmlformat
QSB ?= qsb
FRAG := $(wildcard components/shaders/*.frag)
QML := $(shell find . -name '*.qml' -not -path './.git/*')
SH := $(shell grep -l '^\#!/bin/sh' scripts/* 2>/dev/null)
PY := $(shell grep -l '^\#!/usr/bin/env python3' scripts/* 2>/dev/null)

# Use the dev shell when not in it already: each recipe (one shell, .ONESHELL) runs in it.
# Set after the $(shell) lines above, which need no tools from it.
IN_NIX_SHELL ?=
ifeq ($(IN_NIX_SHELL),)
SHELL := nix
.SHELLFLAGS := develop --quiet -c bash -euo pipefail -c
endif

# The built helper/ (latticectl), for a build that has no nix inside.
HELPER ?=

.PHONY: help build shaders helper test lint fmt fmt-check check quick run symbols docs clean

help: ## List the targets
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-10s %s\n", $$1, $$2}'

build: shaders helper ## Build the shaders and latticectl; QML loads at run time

helper: ## Build latticectl from helper/ (on the remote builder when there is one)
	@mkdir -p .runtime
	if [ -n "$(HELPER)" ]; then ln -sfn "$(HELPER)" .runtime/helper; else nix build .#helper -o .runtime/helper; fi

shaders: $(FRAG:=.qsb) ## Compile changed .frag files to the .qsb Qt loads

# The targets Qt Quick needs: Vulkan, GL ES 2, desktop GL, D3D and Metal.
%.frag.qsb: %.frag
	$(QSB) --glsl "100 es,120,150" --hlsl 50 --msl 12 -o $@ $<

test: helper ## Run the unit tests (pure logic only)
	@node tests/icons.mjs
	node tests/frame.mjs
	node tests/band.mjs
	node tests/place.mjs
	node tests/select.mjs
	node tests/latticectl.mjs
	node tests/span.mjs
	node tests/style.mjs
	node tests/shaders.mjs
	node tests/config.mjs
	node tests/messages.mjs
	node tests/shale.mjs
	node tests/labels.mjs
	node tests/toml.mjs
	node tests/keynames.mjs
	node tests/soundnames.mjs
	node tests/geo.mjs
	node tests/apart.mjs
	node tests/remind.mjs
	node tests/ical.mjs
	node tests/lang.mjs
	node tests/setup.mjs
	node tests/pam.mjs

lint: ## Parse every QML, shell and Python file, run qmllint, lint helper/; fail on a stale .qsb
	@$(MAKE) -s -q shaders || { echo "stale shader: run make shaders"; exit 1; }
	for f in $(QML); do $(QMLFORMAT) "$$f" >/dev/null || { echo "parse error: $$f"; exit 1; }; done
	python3 scripts/qml-lint
	for f in $(SH); do sh -n "$$f"; done
	python3 -m py_compile $(PY)
	[ -n "$(HELPER)" ] || nix build --no-link ".#checks.$$(nix eval --raw --impure --expr builtins.currentSystem).helper-lint"

fmt: ## Format QML in place
	$(QMLFORMAT) -i $(QML)

fmt-check: ## Fail when a QML file is not formatted
	@bad=0; for f in $(QML); do $(QMLFORMAT) "$$f" | cmp -s - "$$f" || { echo "unformatted: $$f"; bad=1; }; done; exit $$bad

quick: fmt-check lint ## Fast checks

check: fmt-check lint test ## Merge gate

run: ## Run Lattice in the foreground
	scripts/qs -p "$(CURDIR)"

docs: ## Regenerate docs/config.md and the tools in README.md from data/
	@node scripts/gen-config-docs.mjs

symbols: ## Regenerate data/symbols.json
	python3 scripts/gen-symbols.py

clean: ## Remove Python caches
	find . -name __pycache__ -type d -prune -exec rm -rf {} +
