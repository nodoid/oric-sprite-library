CA65    ?= ca65
LD65    ?= ld65
PYTHON  ?= python3

BIN     = bin/sprdemo.tap
RELBIN  = bin/sprdemo.bin
OBJ     = build/sprlib.o build/demo.o
RAW     = build/sprdemo.bin

HBIN    = bin/sprhires.tap
HRELBIN = bin/sprhires.bin
HOBJ    = build/sprhires.o build/demo_hires.o
HRAW    = build/sprhires.bin

all: $(BIN) $(RELBIN) $(HBIN) $(HRELBIN)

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

clean:
	rm -rf build

distclean: clean
	rm -f $(BIN) $(RELBIN) $(HBIN) $(HRELBIN)

.PHONY: all build clean distclean
