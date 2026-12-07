# Run hurl files against the OPNsense lab.
#   make level_7        → runs level_7.hurl, prints the response body
#   make level_7 V=1    → same, with full request/response (debug)
#   make level_7 E=2    → runs only entry (request) number 2 of the file
#   make all            → runs every *.hurl in this folder
#   make list           → shows what you can run

# Non-secret vars (url) live here; secrets (KEY/SECRET) stay in automation/.env
VARS    := local.env
SECRETS := ../automation/.env

# --insecure: OPNsense's webGUI uses a self-signed cert, curl would reject it
HURL := hurl --variables-file $(VARS) --variables-file $(SECRETS) --insecure \
        $(if $(V),--very-verbose) \
        $(if $(E),--from-entry $(E) --to-entry $(E))

HURL_FILES := $(sort $(wildcard *.hurl))
TARGETS    := $(HURL_FILES:.hurl=)

# Don't let make's built-in rules guess things for us
MAKEFLAGS += --no-builtin-rules
.SUFFIXES:

.PHONY: all list $(TARGETS)

list:
	@echo "Available: $(TARGETS)"

all: $(TARGETS)

# "make level_7" → hurl ... level_7.hurl
$(TARGETS): %: %.hurl
	@echo "==> $<"
	@$(HURL) $<
	@echo
