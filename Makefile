CA65    ?= ca65
LD65    ?= ld65
PYTHON  ?= python3

BIN     = bin/sprdemo.tap
RELBIN  = bin/sprdemo.bin
OBJ     = build/sprlib.o build/demo.o
RAW     = build/sprdemo.bin

all: $(BIN) $(RELBIN)

build:
	mkdir -p build

build/sprlib.o: src/sprlib.s src/sprlib.inc | build
	$(CA65) -I src -o $@ $<

build/demo.o: src/demo.s src/sprlib.inc | build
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

clean:
	rm -rf build

distclean: clean
	rm -f $(BIN) $(RELBIN)

.PHONY: all build clean distclean
