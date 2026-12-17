PY ?= python
.PHONY: all data run export charts test quick clean

all: data run export charts test

data:
	$(PY) -m p1_rwa_engine.generate_data

run:
	$(PY) -m p1_rwa_engine.run

export:
	$(PY) -m p1_rwa_engine.export_powerbi
	$(PY) -m p1_rwa_engine.powerbi.build_pbip

charts:
	$(PY) -m common.charts

test:
	$(PY) -m pytest -q

quick:
	$(PY) -m p1_rwa_engine.generate_data --scale 0.02
	$(PY) -m p1_rwa_engine.run

clean:
	rm -rf data/loans out/*.duckdb
