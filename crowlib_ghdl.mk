CROWLIB_PATH ?= .
OLO_PATH     ?= $(CROWLIB_PATH)/../open-logic
SDL_PATH     ?= C:/SDL/install
NPCAP_PATH   ?= C:/npcap
WORK_PATH    ?= $(CROWLIB_PATH)/work
GCC          ?= C:/msys64/ucrt64/bin/gcc.exe

CROWLIB_PATH_ABS = $(abspath $(CROWLIB_PATH))
OLO_PATH_ABS     = $(abspath $(OLO_PATH))
SDL_PATH_ABS     = $(abspath $(SDL_PATH))
NPCAP_PATH_ABS   = $(abspath $(NPCAP_PATH))
WORK_PATH_ABS    = $(abspath $(WORK_PATH))

clean::
	del "$(WORK_PATH_ABS)"

work_dir:
	if not exist "$(WORK_PATH_ABS)" mkdir "$(WORK_PATH_ABS)"

olo: work_dir
	cd $(WORK_PATH_ABS) && python $(OLO_PATH_ABS)/tools/yosys/compile_olo.py

analyze:: work_dir
	ghdl -a --std=08 --work=crowlib --workdir=$(WORK_PATH_ABS) -P$(WORK_PATH_ABS)          \
       $(CROWLIB_PATH_ABS)/modules/common_pkg.vhd                                        \
       $(CROWLIB_PATH_ABS)/modules/display/display_pkg.vhd                               \
       $(CROWLIB_PATH_ABS)/modules/network/network_pkg.vhd                               \
       $(CROWLIB_PATH_ABS)/modules/sim_utils/sim_pkg.vhd                                 \
       $(CROWLIB_PATH_ABS)/modules/sim_utils/clk_and_rst/hdl/clk_and_rst.vhd             \
       $(CROWLIB_PATH_ABS)/modules/sim_utils/sim_display/hdl/sim_display.vhd             \
       $(CROWLIB_PATH_ABS)/modules/sim_utils/sim_display/hdl/sim_display_bw.vhd          \
       $(CROWLIB_PATH_ABS)/modules/sim_utils/sim_network/hdl/sim_network.vhd             \
       $(CROWLIB_PATH_ABS)/modules/misc/cellular_automata/hdl/cellular_automata_grid.vhd \
       $(CROWLIB_PATH_ABS)/modules/display/vga_master/hdl/vga_master.vhd                 \
       $(CROWLIB_PATH_ABS)/modules/network/rfc1071/hdl/rfc1071.vhd                       \
       $(CROWLIB_PATH_ABS)/modules/network/rx_header/hdl/rx_header.vhd                   \
       $(CROWLIB_PATH_ABS)/modules/network/rx_header/hdl/rx_eth2_header.vhd              \
       $(CROWLIB_PATH_ABS)/modules/network/rx_header/hdl/rx_ipv4_header.vhd              \
       $(CROWLIB_PATH_ABS)/modules/network/rx_header/hdl/rx_udp_header.vhd               \
       $(CROWLIB_PATH_ABS)/modules/network/rx_header/hdl/rx_dhcp_header.vhd              \
       $(CROWLIB_PATH_ABS)/modules/network/tx_header/hdl/tx_header.vhd                   \
       $(CROWLIB_PATH_ABS)/modules/network/tx_header/hdl/tx_eth2_header.vhd              \
       $(CROWLIB_PATH_ABS)/modules/network/tx_header/hdl/tx_ipv4_header.vhd              \
       $(CROWLIB_PATH_ABS)/modules/network/tx_header/hdl/tx_udp_header.vhd               \
       $(CROWLIB_PATH_ABS)/modules/network/tx_header/hdl/tx_dhcp_header.vhd              \
       $(CROWLIB_PATH_ABS)/modules/network/udp_xcvr/hdl/udp_xcvr.vhd                     \
       $(CROWLIB_PATH_ABS)/modules/network/eth_sys/hdl/eth_sys.vhd

plugin_common:
	ghdl --vpi-compile $(GCC) -c $(CROWLIB_PATH_ABS)/plugins/common.c -o common.o

plugin_display: plugin_common
	copy /Y "$(subst /,\,$(SDL_PATH_ABS)/bin/SDL3.dll)" .
	ghdl --vpi-compile $(GCC) -I$(SDL_PATH_ABS)/include                                \
                            -c $(CROWLIB_PATH_ABS)/plugins/sim_display/sim_display.c \
                            -o sim_display.o
	ghdl --vpi-link $(GCC) common.o sim_display.o -L$(SDL_PATH_ABS)/lib -lSDL3 -o sim_display.vpi

plugin_network: plugin_common
	copy /Y "$(subst /,\,$(NPCAP_PATH_ABS)/bin/*.dll)" .
	ghdl --vpi-compile $(GCC) -I$(NPCAP_PATH_ABS)/include                              \
                            -c $(CROWLIB_PATH_ABS)/plugins/sim_network/sim_network.c \
                            -o sim_network.o
	ghdl --vpi-link $(GCC) common.o sim_network.o -L$(NPCAP_PATH_ABS)/Lib/x64 -lPacket -lwpcap -lws2_32 -o sim_network.vpi

plugins: plugin_display plugin_network
