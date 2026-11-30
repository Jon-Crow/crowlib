library ieee;
  use ieee.std_logic_1164.all;
  use ieee.numeric_std.all;
library crowlib;
  use crowlib.common_pkg.all;
  use crowlib.network_pkg.all;

entity dhcp_ctrl is
  port (
    clk : in  std_logic;
    rst : in  std_logic
  );
end entity dhcp_ctrl;

architecture dhcp_ctrl_arch of dhcp_ctrl is

  type t_dhcp_state is (
    S_DISCOVER,
    S_OFFER,
    S_REQUEST,
    S_PACK,
    S_DONE
  );

  signal dhcp_state_d : t_dhcp_state;
  signal dhcp_state_q : t_dhcp_state;

  signal ip_addr_d    : t_ip_addr;
  signal ip_addr_q    : t_ip_addr;

begin

  c_dhcp_fsm : process(all)
  begin
    dhcp_state_d <= dhcp_state_q;

    ip_addr_d <= ip_addr_q;

    case(dhcp_state_q) is
      when S_DISCOVER =>

      when S_OFFER =>

      when S_REQUEST =>

      when S_PACK =>

      when S_DONE =>

      when others => null;
    end case;
  end process c_dhcp_fsm;

  s_regs : process(clk)
  begin
    if(rising_edge(clk)) then
      if(rst = '1') then

        dhcp_state_q <= S_DISCOVER;

        ip_addr_q    <= (others => '0');

      else

        dhcp_state_q <= dhcp_state_d;

        ip_addr_q    <= ip_addr_d;

      end if;
    end if;
  end process s_regs;

end architecture dhcp_ctrl_arch;
