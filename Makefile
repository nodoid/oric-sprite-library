CA65    ?= ca65
LD65    ?= ld65
CL65    ?= cl65
PYTHON  ?= python3
BAS2TAP ?= bas2tap
BAS2TAP_FOUND := $(shell command -v $(BAS2TAP) 2>/dev/null)
MKBAS   = $(PYTHON) tools/mkbas.py

BIN     = bin/sprdemo.tap
RELBIN  = bin/sprdemo.bin
OBJ     = build/sprlib.o build/demo.o
RAW     = build/sprdemo.bin

HBIN    = bin/sprhires.tap
HRELBIN = bin/sprhires.bin
HOBJ    = build/sprhires.o build/demo_hires.o
HRAW    = build/sprhires.bin

SBIN    = bin/sprswitch.tap
SRELBIN = bin/sprswitch.bin
SOBJ    = build/sprlib.o build/sprhires.o build/demo_switch.o
SRAW    = build/sprswitch.bin

IBIN    = bin/sprimport.tap
ITBIN   = bin/sprimport_text.tap
IRELBIN = bin/sprimport.bin
IOBJ    = build/sprlib.o build/sprhires.o build/demo_import.o
IRAW    = build/sprimport.bin
SAMPLE  = build/sprsample.bin
TSAMPLE = build/sprsample_text.bin

GBIN    = bin/sprgame.tap
GTBIN   = bin/sprgame_text.tap
GRELBIN = bin/sprgame.bin
GOBJ    = build/sprlib.o build/sprhires.o build/game.o
GRAW    = build/sprgamecode.bin
GSAMPLE = build/game_sample.bin
GTSAMPLE = build/game_sample_text.bin

CHBIN   = bin/sprchain.tap
CHTBIN  = bin/sprchain_text.tap
CHAINLOAD = build/chain.tap

# BASIC and C bindings
BCBRAW  = build/sprbasic.bin
BCBREL  = bin/sprbasic.bin
BCBTAP  = bin/sprbasic.tap
CBIN    = bin/sprcdemo.bin
CTAP    = bin/sprcdemo.tap
HCDEMO  = bin/sprcdemoh.bin
HCTAP   = bin/sprcdemoh.tap
CRBIN   = bin/sprcross.bin
CRTAP   = bin/sprcross.tap
LWBIN   = bin/sprlow.bin
LWTAP   = bin/sprlow.tap
BASDEMO = bin/sprbasic_demo.tap

# Tape images are built by the helper scripts in tools/, which are not part of
# the repository.  Without them only the raw binaries and linker maps are built.
TOOLS_FOUND := $(wildcard tools/mktap.py tools/mksample.py)
HAVE_TOOLS  = $(if $(filter 2,$(words $(TOOLS_FOUND))),1,)

ifeq ($(HAVE_TOOLS),)
TAPES =
CHAIN_TAPES =
$(info tools/ not found: building raw binaries only, prebuilt tapes are in bin/)
else
TAPES = $(BIN) $(HBIN) $(SBIN) $(IBIN) $(ITBIN) $(BCBTAP) $(CTAP) $(HCTAP) $(CRTAP) $(LWTAP)
CHAIN_TAPES = $(CHBIN) $(CHTBIN) $(GBIN) $(GTBIN)
ifeq ($(BAS2TAP_FOUND),)
$(info bas2tap not found: chain tapes use tools/mkbas.py, BASIC demo tape skipped)
else
CHAIN_TAPES += $(BASDEMO)
endif
endif

all: $(RELBIN) $(HRELBIN) $(SRELBIN) $(IRELBIN) $(GRELBIN) \
     $(BCBREL) $(CBIN) $(HCDEMO) $(CRBIN) $(LWBIN) build/sprhires_c.o build/sprhb.o \
     build/sprlib_osdk.o $(TAPES) $(CHAIN_TAPES)

build:
	mkdir -p build

build/sprlib.o: src/sprlib.s src/sprlib.inc | build
	$(CA65) -I src -o $@ $<

build/demo.o: src/demo.s src/sprlib.inc | build
	$(CA65) -I src -o $@ $<

build/sprhires.o: src/sprhires.s src/sprhires.inc | build
	$(CA65) -I src -o $@ $<

build/demo_hires.o: src/demo_hires.s src/sprhires.inc | build
	$(CA65) -I src -o $@ $<

build/demo_switch.o: src/demo_switch.s src/sprlib.inc src/sprhires.inc | build
	$(CA65) -I src -o $@ $<

build/demo_import.o: src/demo_import.s src/sprlib.inc src/sprhires.inc | build
	$(CA65) -I src -o $@ $<

build/game.o: src/game.s src/sprlib.inc src/sprhires.inc | build
	$(CA65) -I src -o $@ $<

$(RAW): $(OBJ) src/oric.cfg
	$(LD65) -C src/oric.cfg -m build/sprdemo.map -o $@ $(OBJ)

$(BIN): $(RAW) tools/mktap.py
	@mkdir -p bin
	$(PYTHON) tools/mktap.py $(RAW) $@ 0x0500 SPRDEMO

# Raw binary for disk/ROM loaders (e.g. Telestrat); load at $0500.
$(RELBIN): $(RAW)
	@mkdir -p bin
	cp $< $@

$(HRAW): $(HOBJ) src/oric.cfg
	$(LD65) -C src/oric.cfg -m build/sprhires.map -o $@ $(HOBJ)

$(HBIN): $(HRAW) tools/mktap.py
	@mkdir -p bin
	$(PYTHON) tools/mktap.py $(HRAW) $@ 0x0500 SPRHIRES

$(HRELBIN): $(HRAW)
	@mkdir -p bin
	cp $< $@

$(SRAW): $(SOBJ) src/oric.cfg
	$(LD65) -C src/oric.cfg -m build/sprswitch.map -o $@ $(SOBJ)

$(SBIN): $(SRAW) tools/mktap.py
	@mkdir -p bin
	$(PYTHON) tools/mktap.py $(SRAW) $@ 0x0500 SPRSWITCH

$(SRELBIN): $(SRAW)
	@mkdir -p bin
	cp $< $@

$(IRAW): $(IOBJ) src/oric.cfg
	$(LD65) -C src/oric.cfg -m build/sprimport.map -o $@ $(IOBJ)

$(SAMPLE) $(TSAMPLE) $(GSAMPLE) $(GTSAMPLE): tools/mksample.py | build
	$(PYTHON) tools/mksample.py build

build/sprdata.tap: $(SAMPLE) tools/mktap.py
	$(PYTHON) tools/mktap.py $(SAMPLE) $@ 0x9C00 SPRDATA 0

build/sprdata_text.tap: $(TSAMPLE) tools/mktap.py
	$(PYTHON) tools/mktap.py $(TSAMPLE) $@ 0x9C00 SPRDATA 0

build/sprimport_code.tap: $(IRAW) tools/mktap.py
	$(PYTHON) tools/mktap.py $(IRAW) $@ 0x0500 SPRIMPORT

$(IBIN): build/sprdata.tap build/sprimport_code.tap
	@mkdir -p bin
	cat build/sprdata.tap build/sprimport_code.tap > $@

$(ITBIN): build/sprdata_text.tap build/sprimport_code.tap
	@mkdir -p bin
	cat build/sprdata_text.tap build/sprimport_code.tap > $@

$(IRELBIN): $(IRAW)
	@mkdir -p bin
	cp $< $@

$(GRAW): $(GOBJ) src/oric.cfg
	$(LD65) -C src/oric.cfg -m build/sprgame.map -o $@ $(GOBJ)

build/game_data.tap: $(GSAMPLE) tools/mktap.py
	$(PYTHON) tools/mktap.py $(GSAMPLE) $@ 0x9C00 GAMEDATA 0

build/game_data_text.tap: $(GTSAMPLE) tools/mktap.py
	$(PYTHON) tools/mktap.py $(GTSAMPLE) $@ 0x9C00 GAMEDATA 0

build/game_code.tap: $(GRAW) tools/mktap.py
	$(PYTHON) tools/mktap.py $(GRAW) $@ 0x0500 SPRGAME

$(CHAINLOAD): src/chain.bas tools/mkbas.py
	@mkdir -p build
ifeq ($(BAS2TAP_FOUND),)
	$(MKBAS) $< $@ chain
else
	$(BAS2TAP) -b2t1 $< $@
endif

$(CHBIN): $(CHAINLOAD) build/sprdata.tap build/sprimport_code.tap
	@mkdir -p bin
	cat $(CHAINLOAD) build/sprdata.tap build/sprimport_code.tap > $@

$(CHTBIN): $(CHAINLOAD) build/sprdata_text.tap build/sprimport_code.tap
	@mkdir -p bin
	cat $(CHAINLOAD) build/sprdata_text.tap build/sprimport_code.tap > $@

$(GBIN): $(CHAINLOAD) build/game_data.tap build/game_code.tap
	@mkdir -p bin
	cat $(CHAINLOAD) build/game_data.tap build/game_code.tap > $@

$(GTBIN): $(CHAINLOAD) build/game_data_text.tap build/game_code.tap
	@mkdir -p bin
	cat $(CHAINLOAD) build/game_data_text.tap build/game_code.tap > $@

$(GRELBIN): $(GRAW)
	@mkdir -p bin
	cp $< $@

# --- BASIC and C bindings -------------------------------------------------

build/sprbasic.o: src/sprbasic.s src/sprlib.inc | build
	$(CA65) -I src -o $@ $<

# Text library plus the parameter-block bridge, linked for $9800-$9FFF.
$(BCBRAW): build/sprlib.o build/sprbasic.o src/sprbasic.cfg
	$(LD65) -C src/sprbasic.cfg -m build/sprbasic.map -o $@ build/sprlib.o build/sprbasic.o

$(BCBTAP): $(BCBRAW) tools/mktap.py
	@mkdir -p bin
	$(PYTHON) tools/mktap.py $(BCBRAW) $@ 0x9800 SPRCODE 0

$(BCBREL): $(BCBRAW)
	@mkdir -p bin
	cp $< $@

build/sprlib_c.o: src/sprlib_c.c src/sprlib.h | build
	$(CL65) -t atmos -O -I src -c -o $@ $<

build/sprhires_c.o: src/sprhires_c.c src/sprhires.h | build
	$(CL65) -t atmos -O -I src -c -o $@ $<

build/sprhb.o: src/sprhb.s src/sprhires.inc | build
	$(CA65) -I src -o $@ $<

build/demo_c.o: src/demo_c.c src/sprlib.h | build
	$(CL65) -t atmos -O -I src -c -o $@ $<

$(CBIN): build/demo_c.o build/sprlib.o build/sprbasic.o build/sprlib_c.o src/oric_c.cfg
	@mkdir -p bin
	$(CL65) -t atmos -O -C src/oric_c.cfg -m build/sprcdemo.map -o build/sprcdemo.bin build/demo_c.o build/sprlib.o build/sprbasic.o build/sprlib_c.o
	cp build/sprcdemo.bin $@

$(CTAP): $(CBIN) tools/mktap.py
	@mkdir -p bin
	$(PYTHON) tools/mktap.py $(CBIN) $@ 0x0500 SPRCDEMO

build/demo_c_hires.o: src/demo_c_hires.c src/sprhires.h | build
	$(CL65) -t atmos -O -I src -c -o $@ $<

$(HCDEMO): build/demo_c_hires.o build/sprhires.o build/sprhb.o build/sprhires_c.o src/oric_c.cfg
	@mkdir -p bin
	$(CL65) -t atmos -O -C src/oric_c.cfg -m build/sprcdemoh.map -o build/sprcdemoh.bin build/demo_c_hires.o build/sprhires.o build/sprhb.o build/sprhires_c.o
	cp build/sprcdemoh.bin $@

$(HCTAP): $(HCDEMO) tools/mktap.py
	@mkdir -p bin
	$(PYTHON) tools/mktap.py $(HCDEMO) $@ 0x0500 SPRCDEMOH

build/demo_c_cross.o: src/demo_c_cross.c src/sprhires.h | build
	$(CL65) -t atmos -O -I src -c -o $@ $<

$(CRBIN): build/demo_c_cross.o build/sprhires.o build/sprhb.o build/sprhires_c.o src/oric_c.cfg
	@mkdir -p bin
	$(CL65) -t atmos -O -C src/oric_c.cfg -m build/sprcross.map -o build/sprcross.bin build/demo_c_cross.o build/sprhires.o build/sprhb.o build/sprhires_c.o
	cp build/sprcross.bin $@

$(CRTAP): $(CRBIN) tools/mktap.py
	@mkdir -p bin
	$(PYTHON) tools/mktap.py $(CRBIN) $@ 0x0500 SPRCROSS

build/demo_c_low.o: src/demo_c_low.c src/sprhires.h | build
	$(CL65) -t atmos -O -I src -c -o $@ $<

$(LWBIN): build/demo_c_low.o build/sprhires.o build/sprhb.o build/sprhires_c.o src/oric_c.cfg
	@mkdir -p bin
	$(CL65) -t atmos -O -C src/oric_c.cfg -m build/sprlow.map -o build/sprlow.bin build/demo_c_low.o build/sprhires.o build/sprhb.o build/sprhires_c.o
	cp build/sprlow.bin $@

$(LWTAP): $(LWBIN) tools/mktap.py
	@mkdir -p bin
	$(PYTHON) tools/mktap.py $(LWBIN) $@ 0x0500 SPRLOW

# OSDK C binding: ordinary C, no assembly or linker segments.
build/sprlib_osdk.o: src/sprlib_osdk.c src/sprlib_osdk.h | build
	$(CL65) -t atmos -O -I src -c -o $@ $<

build/sprbasic_loader.tap: src/sprbasic.bas
	@mkdir -p build
	$(BAS2TAP) -b2t1 $< $@

$(BASDEMO): build/sprbasic_loader.tap $(BCBTAP)
	@mkdir -p bin
	cat $< $(BCBTAP) > $@

chain: $(CHBIN) $(CHTBIN) $(GBIN) $(GTBIN)

clean:
	rm -rf build

distclean: clean
	rm -f $(BIN) $(RELBIN) $(HBIN) $(HRELBIN) $(SBIN) $(SRELBIN) \
	$(IBIN) $(ITBIN) $(IRELBIN) $(GBIN) $(GTBIN) $(GRELBIN) \
	$(CHBIN) $(CHTBIN) $(BCBREL) $(BCBTAP) $(CBIN) $(CTAP) $(HCDEMO) $(HCTAP) \
	$(CRBIN) $(CRTAP) $(LWBIN) $(LWTAP) $(BASDEMO)

test: all
	python3 tests/test_hires_composite.py

bench: all
	python3 tests/bench_hires_composite.py

.PHONY: all build chain clean distclean test bench
