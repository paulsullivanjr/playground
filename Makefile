BINARY  := playground
DEFINES := -Dopenssl_3.0.x

.PHONY: build debug run clean

build: | build-dir
	corral run -- ponyc $(DEFINES) --output build

debug: | build-dir
	corral run -- ponyc --debug $(DEFINES) --output build

run: debug
	./build/$(BINARY)

clean:
	rm -rf build

build-dir:
	mkdir -p build
