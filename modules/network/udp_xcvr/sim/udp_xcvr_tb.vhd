library ieee;
  use ieee.std_logic_1164.all;
  use ieee.numeric_std.all;
library crowlib;
  use crowlib.common_pkg.all;
  use crowlib.network_pkg.all;
  use crowlib.sim_pkg.all;
use std.env.finish;

entity udp_xcvr_tb is
end entity udp_xcvr_tb;

architecture udp_xcvr_tb_arch of udp_xcvr_tb is

  signal clk            : std_logic;
  signal rst            : std_logic;

  signal eth2_hdr_in    : t_eth2_header;
  signal ipv4_hdr_in    : t_ipv4_header;
  signal udp_hdr_in     : t_udp_header;

  signal data_in        : t_byte;
  signal data_in_valid  : std_logic;
  signal data_in_last   : std_logic;
  signal data_in_ready  : std_logic;

  signal eth2_hdr_out   : t_eth2_header;
  signal ipv4_hdr_out   : t_ipv4_header;
  signal udp_hdr_out    : t_udp_header;

  signal data_out       : t_byte;
  signal data_out_valid : std_logic;
  signal data_out_last  : std_logic;
  signal data_out_ready : std_logic;

  signal eth_tx_data    : t_byte;
  signal eth_tx_err     : std_logic;
  signal eth_tx_en      : std_logic;

  signal eth_rx_data    : t_byte;
  signal eth_rx_err     : std_logic;
  signal eth_rx_valid   : std_logic;
  signal eth_rx_ready   : std_logic;

begin

  process
  begin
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

  u_dut : entity crowlib.udp_xcvr
    port map (
      clk            => clk,
      rst            => rst,

      eth2_hdr_in    => eth2_hdr_in,
      ipv4_hdr_in    => ipv4_hdr_in,
      udp_hdr_in     => udp_hdr_in,

      data_in        => data_in,
      data_in_valid  => data_in_valid,
      data_in_last   => data_in_last,
      data_in_ready  => data_in_ready,

      eth2_hdr_out   => eth2_hdr_out,
      ipv4_hdr_out   => ipv4_hdr_out,
      udp_hdr_out    => udp_hdr_out,

      data_out       => data_out,
      data_out_valid => data_out_valid,
      data_out_last  => data_out_last,
      data_out_ready => data_out_ready,

      eth_tx_data    => eth_tx_data,
      eth_tx_err     => eth_tx_err,
      eth_tx_en      => eth_tx_en,

      eth_rx_data    => eth_rx_data,
      eth_rx_err     => eth_rx_err,
      eth_rx_valid   => eth_rx_valid,
      eth_rx_ready   => eth_rx_ready
  );

end architecture udp_xcvr_tb_arch;
