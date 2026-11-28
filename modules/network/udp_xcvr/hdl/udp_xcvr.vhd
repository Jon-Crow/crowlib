library ieee;
  use ieee.std_logic_1164.all;
  use ieee.numeric_std.all;
library crowlib;
  use crowlib.common_pkg.all;
  use crowlib.network_pkg.all;
library olo;

entity udp_xcvr is
  port (
    clk            : in  std_logic;
    rst            : in  std_logic;

    eth2_hdr_in    : in  t_eth2_header;
    ipv4_hdr_in    : in  t_ipv4_header;
    udp_hdr_in     : in  t_udp_header;

    data_in        : in  t_byte;
    data_in_valid  : in  std_logic;
    data_in_last   : in  std_logic;
    data_in_ready  : out std_logic;

    eth2_hdr_out   : out t_eth2_header;
    ipv4_hdr_out   : out t_ipv4_header;
    udp_hdr_out    : out t_udp_header;

    data_out       : out t_byte;
    data_out_valid : out std_logic;
    data_out_last  : out std_logic;
    data_out_ready : in  std_logic;

    eth_tx_data    : out t_byte;
    eth_tx_err     : out std_logic;
    eth_tx_en      : out std_logic;

    eth_rx_data    : in  t_byte;
    eth_rx_err     : in  std_logic;
    eth_rx_valid   : in  std_logic;
    eth_rx_ready   : out std_logic
  );
end entity udp_xcvr;

architecture udp_xcvr_arch of udp_xcvr is

  constant K_HEADER_BYTES : natural := K_ETH2_HEADER_BYTES + K_IPV4_HEADER_BYTES + K_UDP_HEADER_BYTES;
  constant K_HEADER_WIDTH : natural := K_HEADER_BYTES*8;

  subtype t_header is std_logic_vector(K_HEADER_WIDTH-1 downto 0);

  signal header_in : t_header;

  signal tx_data  : t_byte;
  signal tx_valid : std_logic;
  signal tx_last  : std_logic;
  signal tx_ready : std_logic;

begin

  header_in <= f_eth2_header_to_slv(eth2_hdr_in) &
               f_ipv4_header_to_slv(ipv4_hdr_in) &
               f_udp_header_to_slv(udp_hdr_in);

  u_tx : entity crowlib.tx_header
    generic map (
      G_HEADER_BYTES => K_HEADER_BYTES
    )
    port map (
      clk            => clk,
      rst            => rst,

      header_in      => header_in,

      data_in        => data_in,
      data_in_valid  => data_in_valid,
      data_in_last   => data_in_last,
      data_in_ready  => data_in_ready,

      data_out       => tx_data,
      data_out_valid => tx_valid,
      data_out_last  => tx_last,
      data_out_ready => tx_ready
  );

  u_out_fifo : entity olo.olo_base_fifo_packet
    generic map (
      Width_g             => K_BYTE_WIDTH,
      Depth_g             => 2048,
      MaxPacketSize_g     => 1500,
      FeatureSet_g        => "DROP_ONLY",
      Optimization_g      => "SPEED",
      RamStyle_g          => "auto",
      RamBehavior_g       => "RBW",
      SmallRamStyle_g     => "auto",
      SmallRamBehavior_g  => "same",
      MaxPackets_g        => 8
    )
    port map (
      Clk           => clk,
      Rst           => rst,

      In_Valid      => tx_valid,
      In_Ready      => tx_ready,
      In_Data       => tx_data,
      In_Last       => tx_last,
      In_Drop       => '0',
      In_IsDropped  => open,

      Out_Valid     => eth_tx_en,
      Out_Ready     => '1',
      Out_Data      => eth_tx_data,
      Out_Size      => open,
      Out_Last      => open,
      Out_Next      => '0',
      Out_Repeat    => '0',

      PacketLevel   => open,
      FreeWords     => open
  );

  eth_tx_err <= '0'; --FIX ME

end architecture udp_xcvr_arch;
