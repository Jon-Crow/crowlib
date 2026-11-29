CROWLIB_PATH ?= ../../../..

USE_SIM_NETWORK ?= false

include $(CROWLIB_PATH)/crowlib_ghdl.mk

clean::
	del *.cf *.ghw *.o *.exe *.vpi *.dll

analyze::
	ghdl -a --std=08 --workdir=$(WORK_PATH_ABS) -P$(WORK_PATH_ABS) udp_xcvr_tb.vhd

compile: analyze
	ghdl -e --std=08 -frelaxed --workdir=$(WORK_PATH_ABS) -P$(WORK_PATH_ABS) udp_xcvr_tb

sim:
	ghdl -r --std=08 --workdir=$(WORK_PATH_ABS) -P$(WORK_PATH_ABS) udp_xcvr_tb -gG_USE_SIM_NETWORK=$(USE_SIM_NETWORK) --ieee-asserts=disable-at-0 --wave=wave.ghw --vpi=sim_network.vpi

view:
	gtkwave -a wave.gtkw wave.ghw
