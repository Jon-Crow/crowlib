CROWLIB_PATH ?= ../../../..

include $(CROWLIB_PATH)/crowlib_ghdl.mk

clean::
	del *.cf *.ghw *.o *.exe *.vpi *.dll

analyze::
	ghdl -a --std=08 --workdir=$(WORK_PATH_ABS) -P$(WORK_PATH_ABS) eth_sys_tb.vhd

compile: analyze
	ghdl -e --std=08 -frelaxed --workdir=$(WORK_PATH_ABS) -P$(WORK_PATH_ABS) eth_sys_tb

sim:
	ghdl -r --std=08 --workdir=$(WORK_PATH_ABS) -P$(WORK_PATH_ABS) eth_sys_tb --ieee-asserts=disable-at-0 --wave=wave.ghw --vpi=sim_network.vpi

view:
	gtkwave -a wave.gtkw wave.ghw
