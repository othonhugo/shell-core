SHELL := /usr/bin/env bash
MAKEFLAGS += --no-print-directory

.SHELLFLAGS := -eu -o pipefail -c
.DEFAULT_GOAL := help

DIST_DIR ?= dist
LIB_DIR  ?= $(shell if [ -d lib ]; then echo lib; else echo acl; fi)
MODULES  := $(wildcard $(LIB_DIR)/core.sh) \
            $(sort $(filter-out $(LIB_DIR)/core.sh $(LIB_DIR)/init.sh,$(wildcard $(LIB_DIR)/*.sh)))

.PHONY: help source build clean

help: ## Show available targets and their descriptions
	@printf 'Usage: make <target>\n\nTargets:\n'
	@awk 'BEGIN {FS = ":.*##[[:space:]]*"} /^[a-zA-Z0-9_.-]+:.*##/ {printf "  %-12s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

source: ## Open an interactive Bash session with shell-core.sh sourced
	@exec bash --init-file <(printf '[ -f ~/.bashrc ] && source ~/.bashrc\nsource "%s/shell-core.sh"\n' "$(CURDIR)")

build: ## Bundle all modules into $(DIST_DIR)/shell-core-<hash>.sh (stripped of comments)
	@mkdir -p "$(DIST_DIR)"
	@tmp="$(DIST_DIR)/.shell-core.tmp"; \
	{ \
		printf '#!/usr/bin/env bash\n'; \
		printf '[ -n "$${_SHELL_CORE_LOADED:-}" ] && return 0\n\n'; \
		for f in $(MODULES); do \
			sed '/^[[:space:]]*#/d' "$$f" | awk 'NF {if (p) print ""; p=0; print; s=1; next} s {p=1}'; \
			printf '\n'; \
		done; \
		printf '_SHELL_CORE_LOADED=1\n'; \
	} > "$$tmp"; \
	bash -n "$$tmp"; \
	hash="$$( \
		if command -v sha256sum >/dev/null 2>&1; then sha256sum "$$tmp" | awk '{print substr($$1,1,8)}'; \
		elif command -v shasum >/dev/null 2>&1; then shasum -a 256 "$$tmp" | awk '{print substr($$1,1,8)}'; \
		elif command -v openssl >/dev/null 2>&1; then openssl dgst -sha256 "$$tmp" | awk '{print substr($$NF,1,8)}'; \
		else printf 'bundle'; fi \
	)"; \
	out="$(DIST_DIR)/shell-core-$$hash.sh"; \
	mv "$$tmp" "$$out"; \
	printf 'Built %s\n' "$$out"

clean: ## Remove generated bundles
	@rm -rf "$(DIST_DIR)"
