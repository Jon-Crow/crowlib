library ieee;
  use ieee.std_logic_1164.all;
  use ieee.numeric_std.all;
library crowlib;
  use crowlib.common_pkg.all;
  use crowlib.network_pkg.all;
  use crowlib.sim_pkg.all;
use std.env.finish;

entity udp_xcvr_tb is
  generic (
    G_USE_SIM_NETWORK : boolean := false
  );
end entity udp_xcvr_tb;

architecture udp_xcvr_tb_arch of udp_xcvr_tb is

  constant K_MAC_ADDRESS        : t_mac_addr := x"FC9D050293FB";
  constant K_TX_PACKET_DATA     : t_byte_arr := f_hex_file_read("tx_payload.txt");
  constant K_RX_PACKET_DATA     : t_byte_arr := f_hex_file_read("rx_payload.txt");
  constant K_RX_PACKET_DATA_BAD : t_byte_arr := f_hex_file_read("rx_payload_bad.txt");

  function f_get_rx_data (
    good : boolean
  ) return t_byte_arr is
  begin
    if(good) then
      return K_RX_PACKET_DATA;
    else
      return K_RX_PACKET_DATA_BAD;
    end if;
  end function f_get_rx_data;

  signal last_dummy : std_logic;

  procedure p_send_packet (
    constant payload    : in  t_byte_arr;
    signal   clk        : in  std_logic;
    signal   data       : out t_byte;
    signal   data_last  : out std_logic;
    signal   data_valid : out std_logic;
    signal   data_ready : in  std_logic
  ) is
  begin

    data_valid <= '1';

    for i in 0 to payload'length-1 loop
      data <= payload(i);
      if(i = payload'length-1) then
        data_last <= '1';
      else
        data_last <= '0';
      end if;
      wait until rising_edge(clk) and data_ready = '1';
    end loop;

    data       <= (others => '0');
    data_valid <= '0';
    data_last  <= '0';

  end procedure p_send_packet;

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

  eth2_hdr_in <= (
    dst_addr => x"FFFFFFFFFFFF",
    src_addr => K_MAC_ADDRESS,
    eth_type => K_ETH2_TYPE_IPV4
  );

  ipv4_hdr_in <= (
    version   => x"4",
    hdr_len   => x"5",
    dscp      => (others => '0'),
    ecn       => (others => '0'),
    total_len => x"0148",
    id        => x"D41E",
    flags     => (others => '0'),
    frag_off  => (others => '0'),
    ttl       => x"80",
    protocol  => K_IPV4_PROTOCOL_UDP,
    checksum  => x"6587",
    src_addr  => (others => '0'),
    dst_addr  => (others => '1')
  );

  udp_hdr_in  <= (
    src_port => x"0044",
    dst_port => x"0043",
    length   => x"0134",
    checksum => x"FDF7"
  );

  process
  begin
    for i in 0 to 99999 loop
      wait until rising_edge(clk);
    end loop;
    finish;
  end process;

  gen_backpressure : if(G_USE_SIM_NETWORK) generate

    data_out_ready <= '1';

  else generate

    process
    begin
      data_out_ready <= '0';
      wait until falling_edge(eth_rx_ready);
      for i in 0 to 15 loop
        wait until rising_edge(clk);
      end loop;
      data_out_ready <= '1';
      wait;
    end process;

  end generate gen_backpressure;

  process
    type t_payload_ptr is access t_byte_arr;

    variable payload_ptr : t_payload_ptr;
  begin
    wait until falling_edge(rst);

    data_in       <= (others => '0');
    data_in_valid <= '0';
    data_in_last  <= '0';

    if(G_USE_SIM_NETWORK = false) then
      eth_rx_data  <= (others => '0');
      eth_rx_err   <= '0';
      eth_rx_valid <= '0';
    end if;

    for i in 0 to 31 loop
      wait until rising_edge(clk);
    end loop;

    p_send_packet(
      K_TX_PACKET_DATA, 
      clk, 
      data_in, 
      data_in_last, 
      data_in_valid, 
      data_in_ready
    );

    wait until falling_edge(eth_tx_en);

    if(G_USE_SIM_NETWORK = false) then
      for i in 0 to 31 loop
        wait until rising_edge(clk);
      end loop;

      for x in 0 to 7 loop

        p_send_packet(
          f_get_rx_data(x mod 2 = 0),
          clk,
          eth_rx_data,
          last_dummy,
          eth_rx_valid,
          eth_rx_ready
        );

        for i in 0 to 7 loop
          wait until rising_edge(clk);
        end loop;
      end loop;
    end if;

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

      eth2_hdr_tx    => eth2_hdr_in,
      ipv4_hdr_tx    => ipv4_hdr_in,
      udp_hdr_tx     => udp_hdr_in,
      calc_checksum  => '1',

      data_in        => data_in,
      data_in_valid  => data_in_valid,
      data_in_last   => data_in_last,
      data_in_ready  => data_in_ready,

      eth2_hdr_rx    => eth2_hdr_out,
      ipv4_hdr_rx    => ipv4_hdr_out,
      udp_hdr_rx     => udp_hdr_out,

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

  gen_sim_network : if G_USE_SIM_NETWORK generate
    u_sim_net : entity crowlib.sim_network
      port map (
        clk            => clk,
        rst            => rst,

        eth_tx_data    => eth_tx_data,
        eth_tx_err     => eth_tx_err,
        eth_tx_en      => eth_tx_en,

        eth_rx_data    => eth_rx_data,
        eth_rx_err     => eth_rx_err,
        eth_rx_valid   => eth_rx_valid,
        eth_rx_ready   => eth_rx_ready
    );
  end generate gen_sim_network;

end architecture udp_xcvr_tb_arch;
