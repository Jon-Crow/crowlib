library ieee;
  use ieee.std_logic_1164.all;
  use ieee.numeric_std.all;
library crowlib;
  use crowlib.common_pkg.all;
  use crowlib.network_pkg.all;
  use crowlib.sim_pkg.all;
use std.env.finish;

entity rfc1071_tb is
end entity rfc1071_tb;

architecture rfc1071_tb_arch of rfc1071_tb is

  constant K_NUM_WORDS : natural := K_IPV4_HEADER_BYTES/2;

  signal clk      : std_logic;
  signal rst      : std_logic;

  signal data     : t_word_arr(0 to K_NUM_WORDS-1);
  signal start    : std_logic;

  signal checksum : t_word;
  signal busy     : std_logic;
  signal done     : std_logic;

  signal ipv4_hdr : t_ipv4_header;

begin

  data <= f_slv_to_word_arr(f_ipv4_header_to_slv(ipv4_hdr));

  process
  begin
    ipv4_hdr <= K_IPV4_HEADER_DEFAULT;
    start    <= '0';

    wait until falling_edge(rst);

    for i in 0 to 31 loop
      wait until rising_edge(clk);
    end loop;

    ipv4_hdr <= (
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
      checksum  => (others => '0'),
      src_addr  => (others => '0'),
      dst_addr  => (others => '1')
    );

    start <= '1';
    wait until rising_edge(clk);
    start <= '0';

    wait until rising_edge(done);

    for i in 0 to 31 loop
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

  u_dut : entity crowlib.rfc1071
    generic map (
      G_NUM_WORDS => K_NUM_WORDS
    )
    port map (
      clk      => clk,
      rst      => rst,

      data     => data,
      start    => start,

      checksum => checksum,
      busy     => busy,
      done     => done
  );

end architecture rfc1071_tb_arch;
