library ieee;
  use ieee.std_logic_1164.all;
library crowlib;
  use crowlib.common_pkg.all;

entity sim_network is
  port(
    clk            : in  std_logic;
    rst            : in  std_logic;

    eth_tx_data    : in  t_byte;
    eth_tx_err     : in  std_logic;
    eth_tx_en      : in  std_logic;

    eth_rx_data    : out t_byte;
    eth_rx_err     : out std_logic;
    eth_rx_valid   : out std_logic;
    eth_rx_ready   : in  std_logic
  );
end entity sim_network;

architecture sim_network_arch of sim_network is

  signal vpi_tag_sim_network : std_logic := '1';

begin

end architecture sim_network_arch;
