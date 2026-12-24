.PHONY: all bronze silver reference gold docs quality test lint

PYTHON := .venv/bin/python
PYTEST := .venv/bin/pytest
RUFF   := .venv/bin/ruff
DBT    := .venv/bin/dbt

DBT_PROJECT := dbt/trade
DBT_PROFILES := dbt/trade

all:
	$(PYTHON) -m trade.pipeline --stage all

bronze:
	$(PYTHON) -m trade.pipeline --stage bronze

silver:
	$(PYTHON) -m trade.pipeline --stage silver

reference:
	$(PYTHON) -m trade.pipeline --stage reference

gold:
	$(PYTHON) -m trade.pipeline --stage gold

docs:
	$(PYTHON) -m trade.pipeline --stage docs

docs-serve:
	$(DBT) docs serve --project-dir $(DBT_PROJECT) --profiles-dir $(DBT_PROFILES)

quality:
	$(PYTHON) -m trade.pipeline --stage quality

test:
	$(PYTEST) -v
	$(DBT) test --project-dir dbt/trade --profiles-dir dbt/trade

lint:
	$(RUFF) check src/ tests/
