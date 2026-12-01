library ieee;
  use ieee.std_logic_1164.all;
  use ieee.numeric_std.all;
library crowlib;
  use crowlib.common_pkg.all;
  use crowlib.network_pkg.all;
library olo;

entity eth_sys is
  generic (
    G_MAC_ADDR : t_mac_addr := (others => '0')
  );
  port (
    clk            : in  std_logic;
    rst            : in  std_logic;

    eth_rx_data    : in  t_byte;
    eth_rx_err     : in  std_logic;
    eth_rx_valid   : in  std_logic;
    eth_rx_ready   : out std_logic;

    arp_header     : out t_arp_header;
    arp_data       : out t_byte;
    arp_data_last  : out std_logic;
    arp_data_valid : out std_logic;
    arp_data_ready : in  std_logic;

    udp_header     : out t_udp_header;
    udp_data       : out t_byte;
    udp_data_last  : out std_logic;
    udp_data_valid : out std_logic;
    udp_data_ready : in  std_logic
  );
end entity eth_sys;

architecture eth_sys_arch of eth_sys is

  type t_eth2_state is (
    S_IDLE,
    S_IPV4,
    S_ARP,
    S_DROP
  );

  type t_ipv4_state is (
    S_IDLE,
    S_ICMP,
    S_UDP,
    S_DROP
  );

  signal eth2_state_d        : t_eth2_state;
  signal eth2_state_q        : t_eth2_state;
  signal ipv4_state_d        : t_ipv4_state;
  signal ipv4_state_q        : t_ipv4_state;

  signal ip_addr_d           : t_ip_addr;
  signal ip_addr_q           : t_ip_addr;

  signal eth_rx_data_d       : t_byte;
  signal eth_rx_data_q       : t_byte;
  signal eth_rx_err_d        : std_logic;
  signal eth_rx_err_q        : std_logic;
  signal eth_rx_valid_d      : std_logic;
  signal eth_rx_valid_q      : std_logic;
  signal eth_rx_last         : std_logic;
  signal eth_rx_ready_int    : std_logic;

  signal rx_fifo_out_data    : t_byte;
  signal rx_fifo_out_last    : std_logic;
  signal rx_fifo_out_valid   : std_logic;
  signal rx_fifo_out_ready   : std_logic;

  signal eth2_data_out         : t_byte;
  signal eth2_data_out_d       : t_byte;
  signal eth2_data_out_q       : t_byte;
  signal eth2_data_out_last    : std_logic;
  signal eth2_data_out_last_d  : std_logic;
  signal eth2_data_out_last_q  : std_logic;
  signal eth2_data_out_valid   : std_logic;
  signal eth2_data_out_valid_d : std_logic;
  signal eth2_data_out_valid_q : std_logic;
  signal eth2_data_out_ready   : std_logic;
  signal eth2_header_out_slv   : t_eth2_header_slv;
  signal eth2_header_out_d     : t_eth2_header;
  signal eth2_header_out_q     : t_eth2_header;

  signal arp_data_in           : t_byte;
  signal arp_data_in_last      : std_logic;
  signal arp_data_in_valid     : std_logic;
  signal arp_data_in_ready     : std_logic;
  signal arp_header_out_slv    : t_arp_header_slv;

  signal ipv4_data_in          : t_byte;
  signal ipv4_data_in_last     : std_logic;
  signal ipv4_data_in_valid    : std_logic;
  signal ipv4_data_in_ready    : std_logic;

  signal ipv4_data_out         : t_byte;
  signal ipv4_data_out_d       : t_byte;
  signal ipv4_data_out_q       : t_byte;
  signal ipv4_data_out_last    : std_logic;
  signal ipv4_data_out_last_d  : std_logic;
  signal ipv4_data_out_last_q  : std_logic;
  signal ipv4_data_out_valid   : std_logic;
  signal ipv4_data_out_valid_d : std_logic;
  signal ipv4_data_out_valid_q : std_logic;
  signal ipv4_data_out_ready   : std_logic;
  signal ipv4_header_out_slv   : t_ipv4_header_slv;
  signal ipv4_header_out_d     : t_ipv4_header;
  signal ipv4_header_out_q     : t_ipv4_header;

  signal udp_data_in           : t_byte;
  signal udp_data_in_last      : std_logic;
  signal udp_data_in_valid     : std_logic;
  signal udp_data_in_ready     : std_logic;
  signal udp_header_out_slv    : t_udp_header_slv;

begin

  eth_rx_ready <= eth_rx_ready_int;

  eth_rx_data_d  <= eth_rx_data  when eth_rx_ready_int = '1' else eth_rx_data_q;
  eth_rx_err_d   <= eth_rx_err   when eth_rx_ready_int = '1' else eth_rx_err_q;
  eth_rx_valid_d <= eth_rx_valid when eth_rx_ready_int = '1' else eth_rx_valid_q;

  eth_rx_last <= '1' when eth_rx_valid_q = '1' and eth_rx_valid = '0' else '0';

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

  u_eth_rx : entity crowlib.rx_header
    generic map (
      G_HEADER_BYTES => K_ETH2_HEADER_BYTES
    )
    port map (
      clk            => clk,
      rst            => rst,

      data_in        => rx_fifo_out_data,
      data_in_last   => rx_fifo_out_last,
      data_in_valid  => rx_fifo_out_valid,
      data_in_ready  => rx_fifo_out_ready,

      data_out       => eth2_data_out,
      data_out_last  => eth2_data_out_last,
      data_out_valid => eth2_data_out_valid,
      data_out_ready => eth2_data_out_ready,

      header_out     => eth2_header_out_slv
  );

  eth2_data_out_d       <= eth2_data_out                             when eth2_data_out_ready = '1' else eth2_data_out_q;
  eth2_data_out_last_d  <= eth2_data_out_last                        when eth2_data_out_ready = '1' else eth2_data_out_last_q;
  eth2_data_out_valid_d <= eth2_data_out_valid                       when eth2_data_out_ready = '1' else eth2_data_out_valid_q;
  eth2_header_out_d     <= f_slv_to_eth2_header(eth2_header_out_slv) when eth2_data_out_ready = '1' else eth2_header_out_q;

  ipv4_data_in      <= eth2_data_out_q;
  ipv4_data_in_last <= eth2_data_out_last_q;

  c_eth2_fsm : process(all)
  begin
    eth2_state_d <= eth2_state_q;

    eth2_data_out_ready <= '0';

    ipv4_data_in_valid <= '0';

    case(eth2_state_q) is
      when S_IDLE =>
        if(eth2_data_out_valid_q = '1') then
          case(eth2_header_out_q.eth_type) is
            when K_ETH2_TYPE_IPV4 => eth2_state_d <= S_IPV4;
            when K_ETH2_TYPE_ARP  => eth2_state_d <= S_ARP;
            when others           => eth2_state_d <= S_DROP;
          end case;
        end if;

        eth2_data_out_ready <= not(eth2_data_out_valid_q);

      when S_IPV4 =>
        if(eth2_data_out_valid_q = '1' and eth2_data_out_last_q = '1') then
          eth2_state_d <= S_IDLE;
        end if;

        eth2_data_out_ready <= ipv4_data_in_ready;
        ipv4_data_in_valid  <= eth2_data_out_valid_q;

      when S_ARP =>
        if(eth2_data_out_valid_q = '1' and eth2_data_out_last_q = '1') then
          eth2_state_d <= S_IDLE;
        end if;

      when S_DROP =>
        if(eth2_data_out_valid_q = '1' and eth2_data_out_last_q = '1') then
          eth2_state_d <= S_IDLE;
        end if;

        eth2_data_out_ready <= '1';

      when others => eth2_state_d <= S_IDLE;
    end case;
  end process c_eth2_fsm;

  u_arp_rx : entity crowlib.rx_header
    generic map (
      G_HEADER_BYTES => K_ARP_HEADER_BYTES
    )
    port map (
      clk            => clk,
      rst            => rst,

      data_in        => arp_data_in,
      data_in_last   => arp_data_in_last,
      data_in_valid  => arp_data_in_valid,
      data_in_ready  => arp_data_in_ready,

      data_out       => arp_data,
      data_out_last  => arp_data_last,
      data_out_valid => arp_data_valid,
      data_out_ready => arp_data_ready,

      header_out     => arp_header_out_slv
  );

  arp_header <= f_slv_to_arp_header(arp_header_out_slv);

  u_ipv4_rx : entity crowlib.rx_header
    generic map (
      G_HEADER_BYTES => K_IPV4_HEADER_BYTES
    )
    port map (
      clk            => clk,
      rst            => rst,

      data_in        => ipv4_data_in,
      data_in_last   => ipv4_data_in_last,
      data_in_valid  => ipv4_data_in_valid,
      data_in_ready  => ipv4_data_in_ready,

      data_out       => ipv4_data_out,
      data_out_last  => ipv4_data_out_last,
      data_out_valid => ipv4_data_out_valid,
      data_out_ready => ipv4_data_out_ready,

      header_out     => ipv4_header_out_slv
  );

  ipv4_data_out_d       <= ipv4_data_out                             when ipv4_data_out_ready = '1' else ipv4_data_out_q;
  ipv4_data_out_last_d  <= ipv4_data_out_last                        when ipv4_data_out_ready = '1' else ipv4_data_out_last_q;
  ipv4_data_out_valid_d <= ipv4_data_out_valid                       when ipv4_data_out_ready = '1' else ipv4_data_out_valid_q;
  ipv4_header_out_d     <= f_slv_to_ipv4_header(ipv4_header_out_slv) when ipv4_data_out_ready = '1' else ipv4_header_out_q;

  udp_data_in      <= ipv4_data_out_q;
  udp_data_in_last <= ipv4_data_out_last_q;

  c_ipv4_fsm : process(all)
  begin
    ipv4_state_d <= ipv4_state_q;

    ipv4_data_out_ready <= '0';

    udp_data_in_valid <= '0';

    case(ipv4_state_q) is
      when S_IDLE =>
        if(ipv4_data_out_valid_q = '1') then
          case(ipv4_header_out_q.protocol) is
            when K_IPV4_PROTOCOL_ICMP => ipv4_state_d <= S_ICMP;
            when K_IPV4_PROTOCOL_UDP  => ipv4_state_d <= S_UDP;
            when others               => ipv4_state_d <= S_DROP;
          end case;
        end if;

        ipv4_data_out_ready <= not(ipv4_data_out_valid_q);
      
      when S_ICMP =>
        if(ipv4_data_out_valid_q = '1' and ipv4_data_out_last_q = '1') then
          ipv4_state_d <= S_IDLE;
        end if;
      
      when S_UDP =>
        if(ipv4_data_out_valid_q = '1' and ipv4_data_out_last_q = '1') then
          ipv4_state_d <= S_IDLE;
        end if;

        ipv4_data_out_ready <= udp_data_in_ready;
        udp_data_in_valid   <= ipv4_data_out_valid_q;
      
      when S_DROP =>
        if(ipv4_data_out_valid_q = '1' and ipv4_data_out_last_q = '1') then
          ipv4_state_d <= S_IDLE;
        end if;

        ipv4_data_out_ready <= '1';
      
      when others => ipv4_state_d <= S_IDLE;
    end case;
  end process c_ipv4_fsm;

  u_udp_rx : entity crowlib.rx_header
    generic map (
      G_HEADER_BYTES => K_UDP_HEADER_BYTES
    )
    port map (
      clk            => clk,
      rst            => rst,

      data_in        => udp_data_in,
      data_in_last   => udp_data_in_last,
      data_in_valid  => udp_data_in_valid,
      data_in_ready  => udp_data_in_ready,

      data_out       => udp_data,
      data_out_last  => udp_data_last,
      data_out_valid => udp_data_valid,
      data_out_ready => udp_data_ready,

      header_out     => udp_header_out_slv
  );

  udp_header <= f_slv_to_udp_header(udp_header_out_slv);

  s_regs : process(clk)
  begin
    if(rising_edge(clk)) then
      if(rst = '1') then

        eth2_state_q          <= S_IDLE;
        ipv4_state_q          <= S_IDLE;

        ip_addr_q             <= (others => '0');

        eth2_data_out_valid_q <= '0';

        ipv4_data_out_valid_q <= '0';

      else

        eth2_state_q          <= eth2_state_d;
        ipv4_state_q          <= ipv4_state_d;

        ip_addr_q             <= ip_addr_d;

        eth_rx_data_q         <= eth_rx_data_d;
        eth_rx_err_q          <= eth_rx_err_d;
        eth_rx_valid_q        <= eth_rx_valid_d;

        eth2_data_out_q       <= eth2_data_out_d;
        eth2_data_out_last_q  <= eth2_data_out_last_d;
        eth2_data_out_valid_q <= eth2_data_out_valid_d;
        eth2_header_out_q     <= eth2_header_out_d;

        ipv4_data_out_q       <= ipv4_data_out_d;
        ipv4_data_out_last_q  <= ipv4_data_out_last_d;
        ipv4_data_out_valid_q <= ipv4_data_out_valid_d;
        ipv4_header_out_q     <= ipv4_header_out_d;

      end if;
    end if;
  end process s_regs;

end architecture eth_sys_arch;
