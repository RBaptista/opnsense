HOST ?= 192.168.1.1
HURL_FILES := $(shell find hurl -name "*.hurl" | sort)
HURL := hurl --variables-file .env --variable host=$(HOST)

.PHONY: api-test api-test-verbose api-report clean

## Run every .hurl file as a test suite
api-test:
	$(HURL) --test $(HURL_FILES)

## Same, with full request/response for debugging
api-test-verbose:
	$(HURL) --test --very-verbose $(HURL_FILES)

## JUnit (for CI) + HTML report in out/
api-report:
	$(HURL) --test --report-junit out/junit.xml --report-html out/html $(HURL_FILES)

clean:
	rm -rf out
