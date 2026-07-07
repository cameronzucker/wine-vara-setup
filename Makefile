.PHONY: check shellcheck test

check: shellcheck test

shellcheck:
	shellcheck bin/wine-vara-setup lib/*.sh test/fakes/*

test:
	bats test/
