SHELL := bash
.SHELLFLAGS := -euo pipefail -c
.ONESHELL:
.DEFAULT_GOAL := help
MAKEFLAGS += --warn-undefined-variables --no-builtin-rules

QMLFORMAT ?= /usr/lib/qt6/bin/qmlformat
QML := $(shell find . -name '*.qml' -not -path './.git/*')
SH := bin/latticectl $(shell grep -l '^\#!/bin/sh' scripts/* 2>/dev/null)
PY := $(shell grep -l '^\#!/usr/bin/env python3' scripts/* 2>/dev/null)

.PHONY: help build test lint fmt fmt-check check quick run switch revert symbols clean

help: ## List the targets
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-10s %s\n", $$1, $$2}'

build: ## Nothing to compile: QML loads at run time
	@true

test: ## Run the unit tests (pure logic only)
	node tests/icons.mjs

lint: ## Parse every QML, shell and Python file
	for f in $(QML); do $(QMLFORMAT) "$$f" >/dev/null || { echo "parse error: $$f"; exit 1; }; done
	for f in $(SH); do sh -n "$$f"; done
	python3 -m py_compile $(PY)

fmt: ## Format QML in place
	$(QMLFORMAT) -i $(QML)

fmt-check: ## Fail when a QML file is not formatted
	bad=0; for f in $(QML); do $(QMLFORMAT) "$$f" | cmp -s - "$$f" || { echo "unformatted: $$f"; bad=1; }; done; exit $$bad

quick: fmt-check lint ## Fast checks

check: fmt-check lint test ## Merge gate

run: ## Run Lattice in the foreground (stop the old shell first: make switch)
	scripts/qs -p "$(CURDIR)"

switch: ## Stop the old quickshell config and start Lattice
	bin/latticectl switch

revert: ## Stop Lattice and start the old quickshell config again
	bin/latticectl revert

symbols: ## Regenerate data/symbols.json
	python3 scripts/gen-symbols.py

clean: ## Remove Python caches
	find . -name __pycache__ -type d -prune -exec rm -rf {} +
