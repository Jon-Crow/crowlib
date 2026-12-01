library ieee;
  use ieee.std_logic_1164.all;
  use ieee.numeric_std.all;
library crowlib;
  use crowlib.common_pkg.all;
  use crowlib.network_pkg.all;
  use crowlib.sim_pkg.all;
use std.env.finish;

entity eth_sys_tb is
end entity eth_sys_tb;

architecture eth_sys_tb_arch of eth_sys_tb is

  signal clk            : std_logic;
  signal rst            : std_logic;

  signal eth_rx_data    : t_byte;
  signal eth_rx_err     : std_logic;
  signal eth_rx_valid   : std_logic;
  signal eth_rx_ready   : std_logic;

  signal arp_header     : t_arp_header;
  signal arp_data       : t_byte;
  signal arp_data_last  : std_logic;
  signal arp_data_valid : std_logic;
  signal arp_data_ready : std_logic;

  signal udp_header     : t_udp_header;
  signal udp_data       : t_byte;
  signal udp_data_last  : std_logic;
  signal udp_data_valid : std_logic;
  signal udp_data_ready : std_logic;

begin

  arp_data_ready <= '1';
  udp_data_ready <= '1';

  process
  begin
    for i in 0 to 3 loop
      wait until falling_edge(eth_rx_valid);
      report "Packet #" & to_string(i+1) & " received.";
    end loop;
    for i in 0 to 999 loop
      wait until rising_edge(clk);
    end loop;
    finish;
  end process;

  u_clk_and_rst : entity crowlib.clk_and_rst
    generic map (
      G_NUM_CLKS => 1,
      G_CLK_PERS => (0 => 5 ns)
    )
    port map (
      clks(0) => clk,
      rsts(0) => rst
  );

  u_dut : entity crowlib.eth_sys
    generic map (
      G_MAC_ADDR => x"123456789ABC"
    )
    port map (
      clk            => clk,
      rst            => rst,

      eth_rx_data    => eth_rx_data,
      eth_rx_err     => eth_rx_err,
      eth_rx_valid   => eth_rx_valid,
      eth_rx_ready   => eth_rx_ready,

      arp_header     => arp_header,
      arp_data       => arp_data,
      arp_data_last  => arp_data_last,
      arp_data_valid => arp_data_valid,
      arp_data_ready => arp_data_ready,

      udp_header     => udp_header,
      udp_data       => udp_data,
      udp_data_last  => udp_data_last,
      udp_data_valid => udp_data_valid,
      udp_data_ready => udp_data_ready
  );

  u_sim_net : entity crowlib.sim_network
    port map (
      clk            => clk,
      rst            => rst,

      eth_tx_data    => (others => '0'),
      eth_tx_err     => '0',
      eth_tx_en      => '0',

      eth_rx_data    => eth_rx_data,
      eth_rx_err     => eth_rx_err,
      eth_rx_valid   => eth_rx_valid,
      eth_rx_ready   => eth_rx_ready
  );

end architecture eth_sys_tb_arch;
