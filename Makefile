# ==============================================================================
#  Interface IP Suite - top-level build and simulation driver
#
#  Every block is described by a manifest at <ip>/tb/<block>/block.mk. This
#  Makefile locates the manifest from BLOCK (or from TEST), then compiles and
#  runs the block's testbench with the selected simulator.
#
#  Quick start:
#      make sim TEST=axil_regbank_smoke_test
#      make regress LIST=axi/axi4_lite/regressions/axil_regbank.list
#      make lint-all
#      make help
# ==============================================================================

SHELL := /bin/bash

SIM       ?= verilator
CFG       ?= default
SEED      ?= 1
WAVES     ?= 0
COV       ?= 0
VERBOSITY ?= 1
PLUSARGS  ?=

VERILATOR ?= verilator
XVLOG     ?= xvlog
XELAB     ?= xelab
XSIM      ?= xsim
GTKWAVE   ?= gtkwave

ROOT := $(CURDIR)

ifeq ($(SEED),random)
  override SEED := $(shell echo $$(( (RANDOM << 15 | RANDOM) + 1 )))
endif
ifeq ($(SEED),0)
  $(error SEED=0 asks Verilator for an unreproducible seed; use a positive value or SEED=random)
endif

# ------------------------------------------------------------------------------
# Block discovery
# ------------------------------------------------------------------------------
ALL_BLOCK_MKS := $(shell find . -path ./build -prune -o -name block.mk -print | sed 's|^\./||' | sort)
ALL_BLOCKS    := $(foreach m,$(ALL_BLOCK_MKS),$(notdir $(patsubst %/,%,$(dir $(m)))))
ALL_LISTS     := $(shell find . -path ./build -prune -o -path '*/regressions/*.list' -print | sed 's|^\./||' | sort)

# A test lives at <ip>/tests/<block>/<test>.svh, so the block follows from it.
ifneq ($(TEST),)
  ifeq ($(BLOCK),)
    TEST_FILE := $(shell find . -path ./build -prune -o -path '*/tests/*/$(TEST).svh' -print | head -1)
    ifeq ($(TEST_FILE),)
      $(error Cannot find test '$(TEST)' (expected <ip>/tests/<block>/$(TEST).svh))
    endif
    BLOCK := $(notdir $(patsubst %/,%,$(dir $(TEST_FILE))))
  endif
endif

ifneq ($(BLOCK),)
  BLOCK_MK := $(filter %/tb/$(BLOCK)/block.mk,$(ALL_BLOCK_MKS))
  ifeq ($(BLOCK_MK),)
    $(error Unknown BLOCK '$(BLOCK)'. Known blocks: $(ALL_BLOCKS))
  endif
  include $(BLOCK_MK)
  ifeq ($(TEST),)
    TEST := $(BLOCK_DEFAULT_TEST)
  endif
  ifeq ($(filter $(CFG),$(BLOCK_CFGS)),)
    $(error Unknown CFG '$(CFG)' for $(BLOCK). Known: $(BLOCK_CFGS))
  endif
endif

# ------------------------------------------------------------------------------
# Derived paths and options
# ------------------------------------------------------------------------------
BUILD_ROOT ?= build
BUILD_TAG  := $(CFG)$(if $(filter 1,$(WAVES)),_waves)$(if $(filter 1,$(COV)),_cov)
BUILD_DIR  := $(BUILD_ROOT)/$(SIM)/$(BLOCK)/$(BUILD_TAG)
RUN_DIR   ?= $(BUILD_DIR)/runs/$(TEST)_s$(SEED)

SRCS    := $(BLOCK_RTL) $(BLOCK_TB)
DEPS    := $(SRCS) $(BLOCK_MK) $(foreach d,$(BLOCK_INCDIRS),$(wildcard $(d)/*.svh))
DEFINES := $(BLOCK_CFG_$(CFG)) $(if $(filter 1,$(WAVES)),IP_WAVES)

WAVE_EXT := $(if $(filter xsim,$(SIM)),vcd,fst)

# Plusargs understood by every testbench (see docs/verification_strategy.md).
TB_PLUSARGS := TEST=$(TEST) SEED=$(SEED) VERBOSITY=$(VERBOSITY) \
               COV_FILE=$(abspath $(RUN_DIR))/func_cov.csv \
               $(if $(filter 1,$(WAVES)),WAVES_FILE=$(abspath $(RUN_DIR))/waves.$(WAVE_EXT)) \
               $(patsubst +%,%,$(PLUSARGS))

# ------------------------------------------------------------------------------
# Verilator
# ------------------------------------------------------------------------------
VLT_OBJ := $(BUILD_DIR)/obj
VLT_BIN := $(VLT_OBJ)/V$(BLOCK_TB_TOP)

# Testbench builds hide lint/style warnings (RTL is linted separately with
# -Wall by `make lint`). Everything else, including USERFATAL from parameter
# checks, stays fatal.
VLT_FLAGS := --binary --timing --assert -j 0 --timescale 1ns/1ps \
             --x-assign unique --x-initial unique \
             -Wno-lint -Wno-style \
             --top-module $(BLOCK_TB_TOP) --Mdir $(VLT_OBJ) \
             $(addprefix -I,$(BLOCK_INCDIRS)) \
             $(addprefix +define+,$(DEFINES)) \
             $(if $(filter 1,$(WAVES)),--trace-fst --trace-structs) \
             $(if $(filter 1,$(COV)),--coverage-line --coverage-user)

VLT_RUN_FLAGS := +verilator+seed+$(SEED) +verilator+rand+reset+2 \
                 $(if $(filter 1,$(COV)),+verilator+coverage+file+$(RUN_DIR)/coverage.dat)

# ------------------------------------------------------------------------------
# Vivado simulator (xsim). Mirrors the riscv-pipelined-cpu flow:
# xvlog (compile) -> xelab (elaborate) -> xsim (run).
# ------------------------------------------------------------------------------
XSIM_SNAPSHOT := $(BLOCK_TB_TOP)_snap
XSIM_COMPILED := $(BUILD_DIR)/.xvlog.done
XSIM_ELABED   := $(BUILD_DIR)/.xelab.done

XVLOG_FLAGS := --sv $(addprefix -i $(ROOT)/,$(BLOCK_INCDIRS)) $(addprefix -d ,$(DEFINES))
XELAB_FLAGS := --timescale 1ns/1ps $(if $(filter 1,$(WAVES)),-debug typical)

# ------------------------------------------------------------------------------
# Targets
# ------------------------------------------------------------------------------
.PHONY: help sim simulate run build compile elab lint lint-all regress regress-all \
        waves list-blocks list-tests check-tools mutate clean require-block

.DEFAULT_GOAL := help

help:
	@echo "Interface IP Suite"
	@echo ""
	@echo "Simulation (Verilator by default; SIM=xsim for the Vivado simulator):"
	@echo "  make sim TEST=<test> [CFG=<cfg>] [SEED=<n>|random] [WAVES=1] [COV=1] [VERBOSITY=0..2]"
	@echo "  make build BLOCK=<block> [CFG=<cfg>]     compile (and elaborate) only"
	@echo "  make waves TEST=<test> [SEED=<n>]        open the waveform of a WAVES=1 run"
	@echo ""
	@echo "Regression:"
	@echo "  make regress LIST=<path/to/list>         run one regression list"
	@echo "  make regress-all                         run every regression list"
	@echo ""
	@echo "Quality:"
	@echo "  make lint BLOCK=<block>                  verilator -Wall on the block RTL, all parameter sets"
	@echo "  make lint-all                            lint every block"
	@echo "  make mutate BLOCK=<block>                check that tests catch injected RTL bugs"
	@echo ""
	@echo "Discovery:"
	@echo "  make list-blocks | list-tests BLOCK=<block> | check-tools"
	@echo ""
	@echo "Blocks: $(ALL_BLOCKS)"

require-block:
	@if [ -z "$(BLOCK)" ]; then echo "error: set BLOCK=<block> or TEST=<test>"; exit 1; fi

sim simulate: run

ifeq ($(SIM),verilator)

build compile: require-block $(VLT_BIN)

elab: build

$(VLT_BIN): $(DEPS)
	@mkdir -p $(BUILD_DIR)
	@echo "[verilator] building $(BLOCK) (CFG=$(CFG)) -> $(BUILD_DIR)"
	@$(VERILATOR) $(VLT_FLAGS) $(SRCS) > $(BUILD_DIR)/build.log 2>&1 || \
	    { grep -E -A6 '^%(Error|Warning)' $(BUILD_DIR)/build.log; \
	      echo "[verilator] build failed, full log: $(BUILD_DIR)/build.log"; exit 1; }
	@grep -E -A6 '^%Warning' $(BUILD_DIR)/build.log || true

run: build
	@mkdir -p $(RUN_DIR)
	@echo "[verilator] $(TEST) CFG=$(CFG) SEED=$(SEED) -> $(RUN_DIR)"
	@set -o pipefail; $(VLT_BIN) $(addprefix +,$(TB_PLUSARGS)) $(VLT_RUN_FLAGS) 2>&1 | tee $(RUN_DIR)/sim.log

waves: require-block
	$(GTKWAVE) $(RUN_DIR)/waves.fst &

else ifeq ($(SIM),xsim)

build: require-block $(XSIM_ELABED)
compile: require-block $(XSIM_COMPILED)
elab: require-block $(XSIM_ELABED)

$(XSIM_COMPILED): $(DEPS)
	@mkdir -p $(BUILD_DIR)
	cd $(BUILD_DIR) && $(XVLOG) $(XVLOG_FLAGS) $(addprefix $(ROOT)/,$(SRCS)) --log xvlog.log
	@touch $@

$(XSIM_ELABED): $(XSIM_COMPILED)
	cd $(BUILD_DIR) && $(XELAB) $(BLOCK_TB_TOP) -s $(XSIM_SNAPSHOT) $(XELAB_FLAGS) --log xelab.log
	@touch $@

run: build
	@mkdir -p $(RUN_DIR)
	@echo "[xsim] $(TEST) CFG=$(CFG) SEED=$(SEED) -> $(RUN_DIR)"
	@set -o pipefail; cd $(BUILD_DIR) && $(XSIM) $(XSIM_SNAPSHOT) -runall -sv_seed $(SEED) \
	    $(addprefix -testplusarg ,$(TB_PLUSARGS)) --log $(abspath $(RUN_DIR))/xsim.log \
	    2>&1 | tee $(abspath $(RUN_DIR))/sim.log

waves: require-block
	cd $(BUILD_DIR) && $(XSIM) $(XSIM_SNAPSHOT) -gui &

else
  $(error Unknown SIM '$(SIM)' (use verilator or xsim))
endif

lint: require-block
	@echo "[lint] $(BLOCK_RTL_TOP): $(words $(BLOCK_LINT_PARAMS)) parameter set(s)"
	@for p in $(BLOCK_LINT_PARAMS); do \
	    echo "  verilator --lint-only -Wall $$p"; \
	    $(VERILATOR) --lint-only --quiet -Wall $$p --top-module $(BLOCK_RTL_TOP) $(BLOCK_RTL) || exit 1; \
	done
	@echo "[lint] $(BLOCK_RTL_TOP): clean"

lint-all:
	@for b in $(ALL_BLOCKS); do $(MAKE) --no-print-directory lint BLOCK=$$b || exit 1; done

regress:
	@if [ -z "$(LIST)" ]; then echo "error: set LIST=<path/to/list>. Lists: $(ALL_LISTS)"; exit 1; fi
	@SIM=$(SIM) ./scripts/run_regression.sh $(LIST)

regress-all:
	@rc=0; for l in $(ALL_LISTS); do SIM=$(SIM) ./scripts/run_regression.sh $$l || rc=1; done; exit $$rc

list-blocks:
	@for m in $(ALL_BLOCK_MKS); do echo "$$(basename $$(dirname $$m))  ($$m)"; done

list-tests: require-block
	@find . -path ./build -prune -o -path '*/tests/$(BLOCK)/*_test.svh' -print | xargs -n1 basename | sed 's/\.svh$$//' | sort

check-tools:
	@./scripts/check_tools.sh

mutate: require-block
	@python3 scripts/run_mutations.py $(BLOCK)

# Prints a make variable, for scripts: make -s print-BLOCK_RTL BLOCK=<block>
print-%:
	@echo '$($*)'

clean:
	rm -rf build
