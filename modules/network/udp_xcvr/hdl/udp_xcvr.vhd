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

    eth2_hdr_tx    : in  t_eth2_header;
    ipv4_hdr_tx    : in  t_ipv4_header;
    udp_hdr_tx     : in  t_udp_header;
    calc_checksum  : in  std_logic;

    data_in        : in  t_byte;
    data_in_valid  : in  std_logic;
    data_in_last   : in  std_logic;
    data_in_ready  : out std_logic;

    eth2_hdr_rx    : out t_eth2_header;
    ipv4_hdr_rx    : out t_ipv4_header;
    udp_hdr_rx     : out t_udp_header;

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

  constant K_IPV4_CHECKSUM_WORD_COUNT : natural := K_IPV4_HEADER_BYTES/2;
  constant K_UDP_CHECKSUM_WORD_COUNT  : natural := K_UDP_HEADER_BYTES/2;

  constant K_HEADER_BYTES : natural := K_ETH2_HEADER_BYTES + K_IPV4_HEADER_BYTES + K_UDP_HEADER_BYTES;
  constant K_HEADER_WIDTH : natural := K_HEADER_BYTES*8;

  type t_checksum_state is (
    S_IDLE,
    S_CALCULATE,
    S_PAYLOAD
  );

  type t_drop_state is (
    S_IDLE,
    S_DROP,
    S_TRANSMIT
  );

  subtype t_header is std_logic_vector(K_HEADER_WIDTH-1 downto 0);

  signal checksum_state_d    : t_checksum_state;
  signal checksum_state_q    : t_checksum_state;
  signal drop_state_d        : t_drop_state;
  signal drop_state_q        : t_drop_state;

  signal data_in_ready_int   : std_logic;
  signal tx_header_ready     : std_logic;

  signal eth2_hdr_tx_d       : t_eth2_header;
  signal eth2_hdr_tx_q       : t_eth2_header;
  signal ipv4_hdr_tx_d       : t_ipv4_header;
  signal ipv4_hdr_tx_q       : t_ipv4_header;
  signal udp_hdr_tx_d        : t_udp_header;
  signal udp_hdr_tx_q        : t_udp_header;
  signal calc_checksum_d     : std_logic;
  signal calc_checksum_q     : std_logic;

  signal ipv4_hdr_mask       : t_ipv4_header;
  signal ipv4_checksum_start : std_logic;
  signal ipv4_checksum       : t_word;
  signal ipv4_checksum_busy  : std_logic;
  signal ipv4_checksum_done  : std_logic;
  
  signal data_in_d           : t_byte;
  signal data_in_q           : t_byte;
  signal data_in_valid_d     : std_logic;
  signal data_in_valid_q     : std_logic;
  signal data_in_last_d      : std_logic;
  signal data_in_last_q      : std_logic;

  signal header_tx           : t_header;

  signal tx_data             : t_byte;
  signal tx_valid            : std_logic;
  signal tx_last             : std_logic;
  signal tx_ready            : std_logic;

  signal eth_rx_data_d       : t_byte;
  signal eth_rx_data_q       : t_byte;
  signal eth_rx_err_d        : std_logic;
  signal eth_rx_err_q        : std_logic;
  signal eth_rx_valid_d      : std_logic;
  signal eth_rx_valid_q      : std_logic;
  signal eth_rx_last         : std_logic;
  signal eth_rx_ready_int    : std_logic;

  signal rx_fifo_out_valid   : std_logic;
  signal rx_fifo_out_ready   : std_logic;
  signal rx_fifo_out_data    : t_byte;
  signal rx_fifo_out_last    : std_logic;

  signal rx_data_out         : t_byte;
  signal rx_data_out_d       : t_byte;
  signal rx_data_out_q       : t_byte;
  signal rx_data_out_valid   : std_logic;
  signal rx_data_out_valid_d : std_logic;
  signal rx_data_out_valid_q : std_logic;
  signal rx_data_out_last    : std_logic;
  signal rx_data_out_last_d  : std_logic;
  signal rx_data_out_last_q  : std_logic;
  signal rx_data_out_ready   : std_logic;

  signal header_rx           : t_header;
  signal eth2_hdr_rx_slv     : t_eth2_header_slv;
  signal ipv4_hdr_rx_slv     : t_ipv4_header_slv;
  signal udp_hdr_rx_slv      : t_udp_header_slv;
  signal eth2_hdr_rx_d       : t_eth2_header;
  signal eth2_hdr_rx_q       : t_eth2_header;
  signal ipv4_hdr_rx_d       : t_ipv4_header;
  signal ipv4_hdr_rx_q       : t_ipv4_header;
  signal udp_hdr_rx_d        : t_udp_header;
  signal udp_hdr_rx_q        : t_udp_header;

begin

  ----------------------------------------------------------------------------------------------------
  -- Transmit
  ----------------------------------------------------------------------------------------------------

  data_in_ready <= data_in_ready_int;

  calc_checksum_d <= calc_checksum when data_in_ready_int = '1' else calc_checksum_q;
  data_in_d       <= data_in       when data_in_ready_int = '1' else data_in_q;
  data_in_valid_d <= data_in_valid when data_in_ready_int = '1' else data_in_valid_q;
  data_in_last_d  <= data_in_last  when data_in_ready_int = '1' else data_in_last_q;
  
  ipv4_hdr_mask <= (
    version   => ipv4_hdr_tx_q.version,
    hdr_len   => ipv4_hdr_tx_q.hdr_len,
    dscp      => ipv4_hdr_tx_q.dscp,
    ecn       => ipv4_hdr_tx_q.ecn,
    total_len => ipv4_hdr_tx_q.total_len,
    id        => ipv4_hdr_tx_q.id,
    flags     => ipv4_hdr_tx_q.flags,
    frag_off  => ipv4_hdr_tx_q.frag_off,
    ttl       => ipv4_hdr_tx_q.ttl,
    protocol  => ipv4_hdr_tx_q.protocol,
    checksum  => (others => '0'),
    src_addr  => ipv4_hdr_tx_q.src_addr,
    dst_addr  => ipv4_hdr_tx_q.dst_addr
  );

  header_tx <= f_eth2_header_to_slv(eth2_hdr_tx_q)  &
               f_ipv4_header_to_slv(ipv4_hdr_tx_q) &
               f_udp_header_to_slv(udp_hdr_tx_q);

  c_checksum_fsm : process(all)
  begin
    checksum_state_d <= checksum_state_q;

    eth2_hdr_tx_d <= eth2_hdr_tx_q;
    ipv4_hdr_tx_d <= ipv4_hdr_tx_q;
    udp_hdr_tx_d  <= udp_hdr_tx_q;

    data_in_ready_int   <= '0';
    ipv4_checksum_start <= '0';

    case(checksum_state_q) is
      when S_IDLE =>
        if(data_in_valid_q = '1') then
          if(calc_checksum_q = '1') then
            checksum_state_d <= S_CALCULATE;
          else
            checksum_state_d <= S_PAYLOAD;
          end if;
        end if;

        eth2_hdr_tx_d <= eth2_hdr_tx;
        ipv4_hdr_tx_d <= ipv4_hdr_tx;
        udp_hdr_tx_d  <= udp_hdr_tx;

        data_in_ready_int   <= tx_header_ready and not(ipv4_checksum_busy);
        ipv4_checksum_start <= data_in_valid_q and calc_checksum_q;

      when S_CALCULATE =>
        if(ipv4_checksum_done = '1') then
          checksum_state_d <= S_PAYLOAD;
        end if;

        ipv4_hdr_tx_d.checksum <= ipv4_checksum;

        data_in_ready_int <= '0';

      when S_PAYLOAD =>
        if(data_in_valid_q = '1' and data_in_last_q = '1') then
          checksum_state_d <= S_IDLE;
        end if;

        data_in_ready_int <= tx_header_ready;

      when others =>

    end case;
  end process c_checksum_fsm;

  u_ipv4_checksum : entity crowlib.rfc1071
    generic map (
      G_NUM_WORDS => K_IPV4_CHECKSUM_WORD_COUNT
    )
    port map (
      clk      => clk,
      rst      => rst,

      data     => f_slv_to_word_arr(f_ipv4_header_to_slv(ipv4_hdr_mask)),
      start    => ipv4_checksum_start,

      checksum => ipv4_checksum,
      busy     => ipv4_checksum_busy,
      done     => ipv4_checksum_done
  );

  u_tx : entity crowlib.tx_header
    generic map (
      G_HEADER_BYTES => K_HEADER_BYTES
    )
    port map (
      clk            => clk,
      rst            => rst,

      header_in      => header_tx,

      data_in        => data_in_q,
      data_in_valid  => data_in_valid_q,
      data_in_last   => data_in_last_q,
      data_in_ready  => tx_header_ready,

      data_out       => tx_data,
      data_out_valid => tx_valid,
      data_out_last  => tx_last,
      data_out_ready => tx_ready
  );

  u_tx_fifo : entity olo.olo_base_fifo_packet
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

  ----------------------------------------------------------------------------------------------------
  -- Receive
  ----------------------------------------------------------------------------------------------------

  eth_rx_ready <= eth_rx_ready_int;

  eth_rx_data_d  <= eth_rx_data  when eth_rx_ready_int = '1' else eth_rx_data_q;
  eth_rx_err_d   <= eth_rx_err   when eth_rx_ready_int = '1' else eth_rx_err_q;
  eth_rx_valid_d <= eth_rx_valid when eth_rx_ready_int = '1' else eth_rx_valid_q;
  eth_rx_last    <= '1' when eth_rx_valid_q = '1' and eth_rx_valid = '0' else '0';

  u_rx_fifo : entity olo.olo_base_fifo_packet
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

      In_Valid      => eth_rx_valid_q,
      In_Ready      => eth_rx_ready_int,
      In_Data       => eth_rx_data_q,
      In_Last       => eth_rx_last,
      In_Drop       => '0',
      In_IsDropped  => open,

      Out_Valid     => rx_fifo_out_valid,
      Out_Ready     => rx_fifo_out_ready,
      Out_Data      => rx_fifo_out_data,
      Out_Size      => open,
      Out_Last      => rx_fifo_out_last,
      Out_Next      => '0',
      Out_Repeat    => '0',

      PacketLevel   => open,
      FreeWords     => open
  );

  u_rx : entity crowlib.rx_header
    generic map (
      G_HEADER_BYTES => K_HEADER_BYTES
    )
    port map (
      clk            => clk,
      rst            => rst,

      data_in        => rx_fifo_out_data,
      data_in_valid  => rx_fifo_out_valid,
      data_in_last   => rx_fifo_out_last,
      data_in_ready  => rx_fifo_out_ready,

      data_out       => rx_data_out,
      data_out_valid => rx_data_out_valid,
      data_out_last  => rx_data_out_last,
      data_out_ready => rx_data_out_ready,

      header_out     => header_rx
  );

  eth2_hdr_rx_slv <= header_rx(                    K_HEADER_WIDTH-1 downto                     K_HEADER_WIDTH-K_ETH2_HEADER_WIDTH);
  ipv4_hdr_rx_slv <= header_rx(K_HEADER_WIDTH-K_ETH2_HEADER_WIDTH-1 downto K_HEADER_WIDTH-K_ETH2_HEADER_WIDTH-K_IPV4_HEADER_WIDTH);
  udp_hdr_rx_slv  <= header_rx(                K_UDP_HEADER_WIDTH-1 downto                                                      0);

  eth2_hdr_rx <= eth2_hdr_rx_q;
  ipv4_hdr_rx <= ipv4_hdr_rx_q;
  udp_hdr_rx  <= udp_hdr_rx_q;

  rx_data_out_d       <= rx_data_out       when rx_data_out_ready = '1' else rx_data_out_q;
  rx_data_out_valid_d <= rx_data_out_valid when rx_data_out_ready = '1' else rx_data_out_valid_q;
  rx_data_out_last_d  <= rx_data_out_last  when rx_data_out_ready = '1' else rx_data_out_last_q;

  data_out      <= rx_data_out_q;
  data_out_last <= rx_data_out_last_q;

  c_drop_fsm : process(all)
  begin
    drop_state_d <= drop_state_q;

    eth2_hdr_rx_d <= eth2_hdr_rx_q;
    ipv4_hdr_rx_d <= ipv4_hdr_rx_q;
    udp_hdr_rx_d  <= udp_hdr_rx_q;

    rx_data_out_ready <= '0';

    data_out_valid <= '0';

    case (drop_state_q) is
      when S_IDLE =>
        if(rx_data_out_valid_q = '1') then
          if(eth2_hdr_rx_q.eth_type = K_ETH2_TYPE_IPV4 and ipv4_hdr_rx_q.protocol = K_IPV4_PROTOCOL_UDP) then
            drop_state_d <= S_TRANSMIT;
          else
            drop_state_d <= S_DROP;
          end if;
        end if;

        eth2_hdr_rx_d <= f_slv_to_eth2_header(eth2_hdr_rx_slv);
        ipv4_hdr_rx_d <= f_slv_to_ipv4_header(ipv4_hdr_rx_slv);
        udp_hdr_rx_d  <= f_slv_to_udp_header (udp_hdr_rx_slv );

        rx_data_out_ready <= not(rx_data_out_valid_q);

      when S_DROP =>
        if(rx_data_out_valid_q = '1' and rx_data_out_last_q = '1') then
          drop_state_d <= S_IDLE;
        end if;

        rx_data_out_ready <= '1';

      when S_TRANSMIT =>
        if(rx_data_out_valid_q = '1' and rx_data_out_last_q = '1') then
          drop_state_d <= S_IDLE;
        end if;

        rx_data_out_ready <= data_out_ready;

        data_out_valid <= rx_data_out_valid_q;

      when others => null;
    end case;
  end process c_drop_fsm;

  s_regs : process(clk)
  begin
    if(rising_edge(clk)) then
      if(rst = '1') then

        checksum_state_q    <= S_IDLE;
        drop_state_q        <= S_IDLE;

        rx_data_out_q       <= (others => '0');
        rx_data_out_valid_q <= '0';
        rx_data_out_last_q  <= '0';

      else

        checksum_state_q    <= checksum_state_d;
        drop_state_q        <= drop_state_d;

        eth2_hdr_tx_q       <= eth2_hdr_tx_d;
        ipv4_hdr_tx_q       <= ipv4_hdr_tx_d;
        udp_hdr_tx_q        <= udp_hdr_tx_d;
        calc_checksum_q     <= calc_checksum_d;

        data_in_q           <= data_in_d;
        data_in_valid_q     <= data_in_valid_d;
        data_in_last_q      <= data_in_last_d;

        eth_rx_data_q       <= eth_rx_data_d;
        eth_rx_err_q        <= eth_rx_err_d;
        eth_rx_valid_q      <= eth_rx_valid_d;

        rx_data_out_q       <= rx_data_out_d;
        rx_data_out_valid_q <= rx_data_out_valid_d;
        rx_data_out_last_q  <= rx_data_out_last_d;

        eth2_hdr_rx_q       <= eth2_hdr_rx_d;
        ipv4_hdr_rx_q       <= ipv4_hdr_rx_d;
        udp_hdr_rx_q        <= udp_hdr_rx_d;

      end if;
    end if;
  end process s_regs;

end architecture udp_xcvr_arch;
