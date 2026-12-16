.DEFAULT_GOAL := help
.PHONY: help build test lint install uninstall restart media setup

help: ## List the targets
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  make %-10s %s\n", $$1, $$2}'

build: ## Build the release binary
	swift build -c release

test: ## Run the tests
	swift test

lint: ## Run the same repository checks as CI
	markdownlint-cli2 "**/*.md"
	yamllint -d "{extends: relaxed, rules: {line-length: disable}}" .github .markdownlint-cli2.yaml
	shellcheck scripts/*.sh .githooks/*
	gitleaks detect --no-banner --redact

install: ## Build, install for your user and start at every login
	@scripts/install.sh

uninstall: ## Stop it and move its files to the Trash; your configuration stays
	@scripts/uninstall.sh

restart: ## Check the configuration and read it again
	@"$$HOME/Library/Application Support/Sphragis/sphragis" check
	launchctl kickstart -k "gui/$$(id -u)/io.github.roccodebellis.sphragis"

media: build ## Render the README animations again
	@scripts/media.sh

setup: ## Install the contributor tools and enable the git hooks
	brew bundle --file=Brewfile
	git config core.hooksPath .githooks
