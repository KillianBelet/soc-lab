.PHONY: help lint test hubtest secrets

help: ## Liste les commandes
	@grep -E '^[a-z-]+:.*##' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-10s %s\n", $$1, $$2}'

lint: ## yamllint et shellcheck
	yamllint -c .yamllint.yml .
	find . \( -path ./.git -o -path ./wazuh/docker/officiel \) -prune -o -name '*.sh' -print0 | xargs -0 -r shellcheck -x

test: ## Tests du garde-fou
	bash scripts/lib/guard_test.sh

hubtest: ## Tests des parseurs, scénarios et règles de pare-feu CrowdSec (Docker requis)
	bash crowdsec/tests/hubtest.sh
	bash crowdsec/tests/appsectest.sh

secrets: ## Recherche de secrets avec gitleaks
	gitleaks detect --source . --config .gitleaks.toml --redact
