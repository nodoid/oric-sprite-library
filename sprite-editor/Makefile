BAS2TAP ?= bas2tap
SOURCE  = src/spredit.bas
TARGET  = bin/spredit.tap

all: $(TARGET)

$(TARGET): $(SOURCE)
	@mkdir -p bin
	$(BAS2TAP) -b2t1 $(SOURCE) $(TARGET)

clean:
	rm -f $(TARGET)

.PHONY: all clean
