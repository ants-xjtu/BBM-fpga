# Targets
TOPTARGETS:= all tmpclean clean distclean program vivado project synthesis implementation

# Subdirectories
SUBDIRS = fpga
# SUBDIRS_CLEAN = $(patsubst %,%.clean,$(SUBDIRS))
SUBDIRS_TEST = tb

.PHONY: $(TOPTARGETS) $(SUBDIRS) $(SUBDIRS_TEST) test clean-test clean-all

# Rules
$(TOPTARGETS): $(SUBDIRS)
$(SUBDIRS):
	$(MAKE) -C $@ $(MAKECMDGOALS)

.PHONY: test
test: $(SUBDIRS_TEST)
	$(MAKE) -C $(SUBDIRS_TEST)

.PHONY: clean-test
clean-test: $(SUBDIRS_TEST)
	$(MAKE) -C $(SUBDIRS_TEST) clean

.PHONY: clean-all
clean-all:
	$(MAKE) clean
	$(MAKE) clean-test