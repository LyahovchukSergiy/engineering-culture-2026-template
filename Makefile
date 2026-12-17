# Контракт курсу: lint, test, run, build. Імена цілей міняти не можна, їх
# перевіряє валідатор. Що саме стоїть за кожною ціллю, вирішуєте ви.

IMAGE ?= starter-service
TAG ?= dev

ifeq ($(OS),Windows_NT)
# Окреме оточення для Windows, щоб Linux і WSL могли використовувати .venv.
VENV ?= venv
PY := $(VENV)/Scripts/python.exe
INSTALL_TARGET := $(VENV)/.installed

WINDOWS_CLEAN = \
	$$ErrorActionPreference = 'Stop'; \
	$$root = (Get-Location).ProviderPath; \
	$$venv = [IO.Path]::GetFullPath((Join-Path $$root '$(VENV)')); \
	if (-not $$venv.StartsWith($$root.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase)) { \
		throw 'VENV must be inside the project directory' \
	}; \
	$$paths = @($$venv, '.pytest_cache', '.ruff_cache'); \
	$$paths += Get-ChildItem -LiteralPath src -Directory -Filter '*.egg-info' | Select-Object -ExpandProperty FullName; \
	$$paths += Get-ChildItem -LiteralPath src, tests, legacy, tools -Recurse -Directory -Filter '__pycache__' | Select-Object -ExpandProperty FullName; \
	foreach ($$path in $$paths) { \
		if (Test-Path -LiteralPath $$path) { Remove-Item -LiteralPath $$path -Recurse -Force } \
	}
else
VENV ?= .venv
PY := $(VENV)/bin/python
PIP := $(VENV)/bin/pip
INSTALL_TARGET := $(VENV)/bin/python
endif

.PHONY: help install lint test run build clean

help:
	@echo "make install  створити $(VENV) і поставити залежності"
	@echo "make lint     перевірити форматування та правила лінтера"
	@echo "make test     прогнати тести"
	@echo "make run      підняти сервіс локально"
	@echo "make build    зібрати образ (працює після ЛР6)"
	@echo "make clean    прибрати $(VENV) і кеші"

ifeq ($(OS),Windows_NT)
$(INSTALL_TARGET): pyproject.toml
	uv venv --allow-existing --python 3.12 "$(VENV)"
	uv pip install --python "$(PY)" -e ".[dev]"
	powershell -NoProfile -Command "New-Item -ItemType File -Force -Path '$(INSTALL_TARGET)' | Out-Null"
else
$(VENV)/bin/python:
	python3 -m venv $(VENV)
	$(PIP) install --upgrade pip
	$(PIP) install -e ".[dev]"
endif

install: $(INSTALL_TARGET)

lint: install
	$(PY) -m ruff format --check .
	$(PY) -m ruff check .

test: install
	$(PY) -m pytest

run: install
ifeq ($(OS),Windows_NT)
	powershell -NoProfile -Command "$$env:APP_RELOAD = '1'; & '$(PY)' -m app; exit $$LASTEXITCODE"
else
	APP_RELOAD=1 $(PY) -m app
endif

build:
	docker build -t $(IMAGE):$(TAG) .

clean:
ifeq ($(OS),Windows_NT)
	powershell -NoProfile -Command "$(WINDOWS_CLEAN)"
else
	rm -rf $(VENV) .pytest_cache .ruff_cache src/*.egg-info
	find . -name "__pycache__" -type d -prune -exec rm -rf {} +
endif