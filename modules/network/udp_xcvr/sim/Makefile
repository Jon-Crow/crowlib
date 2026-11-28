CROWLIB_PATH ?= ../../../..

include $(CROWLIB_PATH)/crowlib_ghdl.mk

clean:
	del *.cf *.ghw *.o *.exe *.vpi *.dll

analyze::
	ghdl -a --std=08 udp_xcvr_tb.vhd

compile: analyze
	ghdl -e --std=08 -frelaxed udp_xcvr_tb

sim:
	ghdl -r --std=08 udp_xcvr_tb --ieee-asserts=disable-at-0 --wave=wave.ghw --vpi=sim_network.vpi

view:
	gtkwave -a wave.gtkw wave.ghw
