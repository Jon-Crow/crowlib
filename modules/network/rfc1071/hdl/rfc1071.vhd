library ieee;
  use ieee.std_logic_1164.all;
  use ieee.std_logic_misc.all;
  use ieee.numeric_std.all;
  use ieee.math_real.all;
library crowlib;
  use crowlib.common_pkg.all;

entity rfc1071 is
  generic (
    G_NUM_WORDS : positive := 8
  );
  port (
    clk      : in  std_logic;
    rst      : in  std_logic;

    data     : in  t_word_arr(0 to G_NUM_WORDS-1);
    start    : in  std_logic;

    checksum : out t_word;
    busy     : out std_logic;
    done     : out std_logic
  );
end entity rfc1071;

architecture rfc1071_arch of rfc1071 is

  constant K_COUNTER_WIDTH : natural := integer(ceil(log2(real(G_NUM_WORDS))));
  constant K_ACC_WIDTH     : natural := 32;

  subtype t_counter is unsigned(K_COUNTER_WIDTH-1 downto 0);
  subtype t_acc     is unsigned(K_ACC_WIDTH-1     downto 0);

  constant K_COUNTER_TARGET : t_counter := to_unsigned(G_NUM_WORDS-1, K_COUNTER_WIDTH);

  type t_state is (
    S_IDLE,
    S_ACC,
    S_FOLD,
    S_DONE
  );

  signal state_d : t_state;
  signal state_q : t_state;
  signal cnt_d   : t_counter;
  signal cnt_q   : t_counter;
  signal acc_d   : t_acc;
  signal acc_q   : t_acc;
  signal data_d  : t_word_arr(0 to G_NUM_WORDS-1);
  signal data_q  : t_word_arr(0 to G_NUM_WORDS-1);

begin

  checksum <= not(std_logic_vector(acc_q(K_WORD_WIDTH-1 downto 0)));

  c_fsm : process(all)
  begin
    state_d <= state_q;
    cnt_d   <= cnt_q;
    acc_d   <= acc_q;
    data_d  <= data_q;

    busy <= '1';
    done <= '0';

    case(state_q) is
      when S_IDLE =>
        if(start = '1') then
          state_d <= S_ACC;
        end if;

        cnt_d  <= (others => '0');
        acc_d  <= (others => '0');
        data_d <= data;
        busy   <= '0';

      when S_ACC =>
        if(cnt_q = K_COUNTER_TARGET) then
          state_d <= S_FOLD;
        end if;

        cnt_d <= cnt_q + to_unsigned(1, K_COUNTER_WIDTH);
        acc_d <= acc_q + resize(unsigned(data_q(to_integer(cnt_q))), K_ACC_WIDTH);

      when S_FOLD =>
        if(or_reduce(std_logic_vector(acc_q(K_ACC_WIDTH-1 downto K_WORD_WIDTH))) = '0') then
          state_d <= S_DONE;
        else
        end if;

        acc_d <= resize(acc_q(K_WORD_WIDTH-1 downto            0), K_ACC_WIDTH) + 
                 resize(acc_q( K_ACC_WIDTH-1 downto K_WORD_WIDTH), K_ACC_WIDTH);

      when S_DONE =>
        state_d <= S_IDLE;

        done <= '1';

      when others => null;
    end case;
  end process c_fsm;

  s_regs : process(clk)
  begin
    if(rising_edge(clk)) then
      if(rst = '1') then

        state_q <= S_IDLE;

      else

        state_q <= state_d;
        cnt_q   <= cnt_d;
        acc_q   <= acc_d;
        data_q  <= data_d;

      end if;
    end if;
  end process s_regs;

end architecture rfc1071_arch;
