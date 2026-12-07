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

QMLFORMAT ?= /usr/lib/qt6/bin/qmlformat
QSB ?= /usr/lib/qt6/bin/qsb
FRAG := $(wildcard components/shaders/*.frag)
QML := $(shell find . -name '*.qml' -not -path './.git/*')
SH := bin/latticectl $(shell grep -l '^\#!/bin/sh' scripts/* 2>/dev/null)
PY := $(shell grep -l '^\#!/usr/bin/env python3' scripts/* 2>/dev/null)

.PHONY: help build shaders test lint fmt fmt-check check quick run symbols clean

help: ## List the targets
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-10s %s\n", $$1, $$2}'

build: shaders ## Compile the shaders; QML loads at run time

shaders: $(FRAG:=.qsb) ## Compile changed .frag files to the .qsb Qt loads

# The targets Qt Quick needs: Vulkan, GL ES 2, desktop GL, D3D and Metal.
%.frag.qsb: %.frag
	$(QSB) --glsl "100 es,120,150" --hlsl 50 --msl 12 -o $@ $<

test: ## Run the unit tests (pure logic only)
	@node tests/icons.mjs
	@node tests/frame.mjs
	@node tests/style.mjs

lint: ## Parse every QML, shell and Python file; fail on a stale .qsb
	@$(MAKE) -s -q shaders || { echo "stale shader: run make shaders"; exit 1; }
	@for f in $(QML); do $(QMLFORMAT) "$$f" >/dev/null || { echo "parse error: $$f"; exit 1; }; done
	@for f in $(SH); do sh -n "$$f"; done
	@python3 -m py_compile $(PY)

fmt: ## Format QML in place
	$(QMLFORMAT) -i $(QML)

fmt-check: ## Fail when a QML file is not formatted
	@bad=0; for f in $(QML); do $(QMLFORMAT) "$$f" | cmp -s - "$$f" || { echo "unformatted: $$f"; bad=1; }; done; exit $$bad

quick: fmt-check lint ## Fast checks

check: fmt-check lint test ## Merge gate

run: ## Run Lattice in the foreground
	scripts/qs -p "$(CURDIR)"

symbols: ## Regenerate data/symbols.json
	python3 scripts/gen-symbols.py

clean: ## Remove Python caches
	find . -name __pycache__ -type d -prune -exec rm -rf {} +
