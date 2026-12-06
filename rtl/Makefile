STD := --std=08
GHDL := ghdl
BUILD := build
WAVES := waves
VHDL := sample_buf serial_executor block_worker block_controller
VHDL_PACKAGES := parallel_iir
SRCS := $(foreach file, $(VHDL), src/$(file).vhd)
PACKAGES := $(foreach file, $(VHDL_PACKAGES), packages/$(file).vhd)
WORKER_TB_SRCS := testbenches/block_worker_tb.vhd 
SERIAL_EXECUTOR_TB_SRCS := testbenches/serial_executor_tb.vhd


.PHONY : block_worker_tb clean 

$(BUILD): 
	mkdir -p $@

$(WAVES):
	mkdir -p $@

block_worker_tb : $(BUILD)/block_worker_tb \
	| $(BUILD) $(WAVES)
	$(BUILD)/$@ --stop-time=600ns --wave=$(WAVES)/$@.ghw

$(BUILD)/block_worker_tb : $(PACKAGES) $(SRCS) $(WORKER_TB_SRCS) | $(BUILD)
	$(GHDL) -i $(STD) --workdir=$(BUILD) $^
	$(GHDL) -m $(STD) --workdir=$(BUILD) -o $@ $(notdir $@)

serial_executor_tb : $(BUILD)/serial_executor_tb \
	| $(BUILD) $(WAVES)
	$(BUILD)/$@ --stop-time=10us --wave=$(WAVES)/$@.ghw
	
$(BUILD)/serial_executor_tb : $(PACKAGES) $(SRCS) $(SERIAL_EXECUTOR_TB_SRCS) | $(BUILD)
	$(GHDL) -i $(STD) --workdir=$(BUILD) $^
	$(GHDL) -m $(STD) --workdir=$(BUILD) -o $@ $(notdir $@)

TOP_TB_SRCS := src/top.vhd src/top_unrolled.vhd testbenches/top_tb.vhd
VEC := ../simulation/vectors
TB_P ?= 64
TB_L ?= 256
TB_H ?= 63
TB_BITS ?= 8
TB_A ?= 61
TB_D ?= 64
TB_GROUPS ?= 8
TB_SEED ?= 1
TB_VALID ?= 100
TB_DUT ?= parallel
TB_LAYOUT := $(if $(filter unrolled,$(TB_DUT)),serial,parallel)
TB_GENERICS := -gP=$(TB_P) -gL=$(TB_L) -gH=$(TB_H) -gBITS=$(TB_BITS) -gA=$(TB_A) -gD=$(TB_D) \
	-gVALID_PCT=$(TB_VALID) -gSEED=$(TB_SEED) -gDUT=$(TB_DUT) -gIN_FILE=$(VEC)/top_in.txt -gEXP_FILE=$(VEC)/top_exp.txt

.PHONY : top_tb top_vectors

top_vectors :
	python3 ../simulation/gen_top_vectors.py --P $(TB_P) --L $(TB_L) --H $(TB_H) --BITS $(TB_BITS) \
		--A $(TB_A) --D $(TB_D) --groups $(TB_GROUPS) --seed $(TB_SEED) --layout $(TB_LAYOUT) --outdir $(VEC)

top_tb : $(BUILD)/top_tb top_vectors | $(BUILD) $(WAVES)
	$(BUILD)/$@ $(TB_GENERICS) --wave=$(WAVES)/$@.ghw

$(BUILD)/top_tb : $(PACKAGES) $(SRCS) $(TOP_TB_SRCS) | $(BUILD)
	$(GHDL) -i $(STD) --workdir=$(BUILD) $^
	$(GHDL) -m $(STD) --workdir=$(BUILD) -o $@ $(notdir $@)

clean :
	rm -rf $(BUILD)
