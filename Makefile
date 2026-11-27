XCODEBUILD = xcodebuild
BUILD_SCHEME = SQLite Mac
IOS_SIMULATOR = iPhone 17
IOS_VERSION = 26.5

# tool settings
SWIFTLINT_VERSION=0.63.1
SWIFTLINT=bin/swiftlint-$(SWIFTLINT_VERSION)
SWIFTLINT_URL=https://github.com/realm/SwiftLint/releases/download/$(SWIFTLINT_VERSION)/portable_swiftlint.zip
XCBEAUTIFY_VERSION=3.2.1
XCBEAUTIFY=bin/xcbeautify-$(XCBEAUTIFY_VERSION)
ifeq ($(shell uname), Linux)
	XCBEAUTIFY_PLATFORM=x86_64-unknown-linux-gnu.tar.xz
else
	XCBEAUTIFY_PLATFORM=universal-apple-macosx.zip
endif
XCBEAUTIFY_URL=https://github.com/cpisciotta/xcbeautify/releases/download/$(XCBEAUTIFY_VERSION)/xcbeautify-$(XCBEAUTIFY_VERSION)-$(XCBEAUTIFY_PLATFORM)
CURL_OPTS=--fail --silent -L --retry 3
COVERAGE_TOTAL_MIN=97.5
COVERAGE_FILE_MIN=90
ifeq ($(shell uname), Linux)
	LLVM_COV=llvm-cov
else
	LLVM_COV=xcrun llvm-cov
endif

ifeq ($(BUILD_SCHEME),SQLite iOS)
	BUILD_ARGUMENTS = -scheme "$(BUILD_SCHEME)" -destination "platform=iOS Simulator,name=$(IOS_SIMULATOR),OS=$(IOS_VERSION)"
else
	BUILD_ARGUMENTS = -scheme "$(BUILD_SCHEME)"
endif

test: $(XCBEAUTIFY)
	set -o pipefail; \
	$(XCODEBUILD) $(BUILD_ARGUMENTS) test | $(XCBEAUTIFY)

build: $(XCBEAUTIFY)
	set -o pipefail; \
	$(XCODEBUILD) $(BUILD_ARGUMENTS) | $(XCBEAUTIFY)

lint: $(SWIFTLINT)
	$< --strict

lint-fix: $(SWIFTLINT)
	$< --fix

clean:
	$(XCODEBUILD) $(BUILD_ARGUMENTS) clean

repl:
	@$(XCODEBUILD) $(BUILD_ARGUMENTS) -derivedDataPath $(TMPDIR)/SQLite.swift > /dev/null && \
		swift repl -F '$(TMPDIR)/SQLite.swift/Build/Products/Debug'

sloc:
	@zsh -c "grep -vE '^ *//|^$$' Sources/**/*.{swift,h} | wc -l"

# Line coverage gate for the files under Sources/: fails below
# COVERAGE_TOTAL_MIN in total or below COVERAGE_FILE_MIN for any single file,
# and when llvm-cov fails or prints no TOTAL row. Run it from the checkout's
# root (or with make -C <checkout>). llvm-cov resolves the path Sources against
# the folder it runs in, and runs without PWD so that it takes that folder's real
# path, which SwiftPM records, also when a symbolic link leads to the checkout.
coverage:
	swift test --enable-code-coverage
	@set -e; \
	CODECOV=$$(dirname "$$(swift test --show-codecov-path)"); \
	BINARY=$$(find "$$(dirname "$$CODECOV")" -maxdepth 1 -name '*.xctest' | head -1); \
	if [ -d "$$BINARY" ]; then BINARY=$$(find "$$BINARY/Contents/MacOS" -maxdepth 1 -type f | head -1); fi; \
	REPORT=$$(env -u PWD $(LLVM_COV) report "$$BINARY" -instr-profile "$$CODECOV/default.profdata" Sources); \
	printf '%s\n' "$$REPORT" | \
	awk -v total=$(COVERAGE_TOTAL_MIN) -v file=$(COVERAGE_FILE_MIN) ' \
		NF >= 10 && $$1 != "Filename" { \
			cover = $$(NF-3); sub("%", "", cover); \
			printf "%-44s %6s lines %5s missed %7s%%\n", $$1, $$(NF-5), $$(NF-4), cover; \
			if ($$1 == "TOTAL") { \
				seen = 1; \
				if (cover + 0 < total) { failed = 1; print "FAIL: total line coverage " cover "% is below " total "%" } \
			} else if (cover + 0 < file) { failed = 1; print "FAIL: " $$1 " is below " file "%" } \
		} \
		END { if (!seen) { print "FAIL: llvm-cov produced no report (no TOTAL row)"; exit 1 }; exit failed }'

# Runs the SPM integration package in Tests/SPM. It names the library "SQLite.swift", and
# SwiftPM names a path dependency after its folder, so `cd Tests/SPM && swift run` resolves only
# in a checkout named SQLite.swift. This target copies the library and Tests/SPM into
# SPM_CHECKOUT, whose last folder must stay SQLite.swift, and runs `swift $(SPM)` there, whatever
# this checkout is called. SPM is the swift subcommand, as in `SPM=run ./run-tests.sh`.
SPM ?= run
SPM_CHECKOUT = .build/spm/SQLite.swift

spm:
	mkdir -p "$(SPM_CHECKOUT)/Tests"
	rsync -a --delete Package.swift Sources "$(SPM_CHECKOUT)/"
	rsync -a --delete --exclude .build --exclude .swiftpm Tests/SPM "$(SPM_CHECKOUT)/Tests/"
	cd "$(SPM_CHECKOUT)/Tests/SPM" && swift $(SPM)

$(SWIFTLINT):
	set -e ; \
	curl $(CURL_OPTS) $(SWIFTLINT_URL) -o swiftlint.zip; \
	unzip -o swiftlint.zip swiftlint; \
	mkdir -p bin; \
	mv swiftlint $@ && rm -f swiftlint.zip

$(XCBEAUTIFY):
	set -e; \
	FILE=$(XCBEAUTIFY_PLATFORM); \
	curl $(CURL_OPTS) $(XCBEAUTIFY_URL) -o $$FILE; \
	case "$${FILE#*.}" in \
	  "zip") \
		unzip -o $$FILE release/xcbeautify; \
		;; \
	  "tar.xz") \
	  	tar -xvf $$FILE release/xcbeautify; \
		;; \
	  *) \
		echo "unknown extension $${FILE#*.}!"; \
		exit 1; \
		;; \
	esac; \
	mkdir -p bin; \
	mv release/xcbeautify $@ && rm -f $$FILE;

.PHONY: test clean repl sloc coverage spm
