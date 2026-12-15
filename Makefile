# Orbit build, run, snapshot and ship. `make help` lists the targets.
# The installed app comes from `main`, exported to build/ship, never from the working tree.

SHELL := /bin/bash
.SHELLFLAGS := -euo pipefail -c

ROOT       := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
SCHEME     := Orbit
DEST       := platform=macOS,arch=arm64
DEBUG_APP  := $(ROOT)/DerivedData/Build/Products/Debug/Orbit.app
DEBUG_BIN  := $(DEBUG_APP)/Contents/MacOS/Orbit
SHIP       := $(ROOT)/build/ship
RELEASE_APP := $(SHIP)/DD/Build/Products/Release/Orbit.app
INSTALLED  := /Applications/Orbit.app
LSREGISTER := /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
# Launch arguments for `make run`, e.g. ARGS="-seed -route app/vivi".
ARGS       ?= -seed
ROUTE      ?= overview
OUT        ?= /private/tmp/claude-501/orbit.png
EXTRA      ?=

.PHONY: help gen build run shot roundtrip actioncheck release-check export build-release install ship clean

help: ## List targets
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  make %-14s %s\n", $$1, $$2}'

gen: ## Regenerate the Xcode project from project.yml
	xcodegen generate --spec "$(ROOT)/project.yml" --project "$(ROOT)"

build: gen ## Debug build into DerivedData
	xcodebuild -project "$(ROOT)/Orbit.xcodeproj" -scheme $(SCHEME) -configuration Debug \
		-destination "$(DEST)" -derivedDataPath "$(ROOT)/DerivedData" -quiet build

run: build ## Debug build, opened in the background (ARGS="-seed -route app/vivi")
	open -g "$(DEBUG_APP)" --args $(ARGS)

shot: build ## Off-screen PNG with -seed data (ROUTE=app/vivi OUT=/private/tmp/claude-501/x.png EXTRA=-light)
	"$(DEBUG_BIN)" -seed -route "$(ROUTE)" -snapshot "$(OUT)" $(EXTRA)

roundtrip: build ## Card parse/write check on the seed cards (prints OK/DIFF, edits, store and cost checks)
	"$(DEBUG_BIN)" -seed -roundtrip

actioncheck: build ## Approval gate and command runner check on the seed copy (hang and sleep actions only)
	"$(DEBUG_BIN)" -seed -actionCheck

release-check: gen ## Release build of the working tree into DerivedData-release (no export, no install)
	xcodebuild -project "$(ROOT)/Orbit.xcodeproj" -scheme $(SCHEME) -configuration Release \
		-destination "$(DEST)" -derivedDataPath "$(ROOT)/DerivedData-release" -allowProvisioningUpdates -quiet build

export: ## Fast-forward main to develop and export main to build/ship
	git -C "$(ROOT)" fetch . develop:main
	rm -rf "$(SHIP)"
	mkdir -p "$(SHIP)/src"
	git -C "$(ROOT)" archive main | tar -x -C "$(SHIP)/src"
	xcodegen generate --spec "$(SHIP)/src/project.yml" --project "$(SHIP)/src"
	@echo "Exported main at $$(git -C "$(ROOT)" rev-parse --short main), version $$(awk -F'"' '/^ +MARKETING_VERSION:/ {print $$2}' "$(SHIP)/src/project.yml")"

build-release: ## Release build from the export
	xcodebuild -project "$(SHIP)/src/Orbit.xcodeproj" -scheme $(SCHEME) -configuration Release \
		-destination "$(DEST)" -derivedDataPath "$(SHIP)/DD" -allowProvisioningUpdates -quiet build

install: ## Replace /Applications/Orbit.app with the exported build and open it in the background
	@# Quit by Apple Events, so the app ends cleanly.
	-osascript -e 'tell application "$(INSTALLED)" to quit' 2>/dev/null
	@# Open right after quit hands the launch to the quitting app, and nothing runs.
	@for i in $$(seq 50); do pgrep -qf "$(INSTALLED)/Contents/MacOS" || break; sleep 0.2; done
	@# An open sheet or file picker refuses the quit; the old build then keeps running.
	@! pgrep -qf "$(INSTALLED)/Contents/MacOS" || echo "WARNING: Orbit did not quit (a sheet or dialog open?). Quit it and open it again to run the new build."
	rm -rf "$(INSTALLED)"
	ditto "$(RELEASE_APP)" "$(INSTALLED)"
	codesign --verify --deep --strict "$(INSTALLED)"
	$(LSREGISTER) -f "$(INSTALLED)"
	open -g "$(INSTALLED)"

ship: export build-release install ## Everything: main ← develop, Release build, replace /Applications/Orbit.app
	@echo "Shipped $$(git -C "$(ROOT)" rev-parse --short main) to /Applications/Orbit.app."

clean: ## Remove build/ (exports)
	rm -rf "$(ROOT)/build"
