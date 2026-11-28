library ieee;
  use ieee.std_logic_1164.all;
  use ieee.numeric_std.all;
  use ieee.math_real.all;

package common_pkg is

  constant K_BYTE_WIDTH  : natural := 8;
  constant K_WORD_WIDTH  : natural := 16;
  constant K_DWORD_WIDTH : natural := 32;
  constant K_QWORD_WIDTH : natural := 64;

  subtype t_byte  is std_logic_vector(K_BYTE_WIDTH-1 downto 0);
  subtype t_word  is std_logic_vector(K_WORD_WIDTH-1 downto 0);
  subtype t_dword is std_logic_vector(K_DWORD_WIDTH-1 downto 0);
  subtype t_qword is std_logic_vector(K_QWORD_WIDTH-1 downto 0);

  subtype t_byte_uns  is unsigned(K_BYTE_WIDTH-1 downto 0);
  subtype t_word_uns  is unsigned(K_WORD_WIDTH-1 downto 0);
  subtype t_dword_uns is unsigned(K_DWORD_WIDTH-1 downto 0);
  subtype t_qword_uns is unsigned(K_QWORD_WIDTH-1 downto 0);

  subtype t_byte_sgn  is signed(K_BYTE_WIDTH-1 downto 0);
  subtype t_word_sgn  is signed(K_WORD_WIDTH-1 downto 0);
  subtype t_dword_sgn is signed(K_DWORD_WIDTH-1 downto 0);
  subtype t_qword_sgn is signed(K_QWORD_WIDTH-1 downto 0);

  constant K_BYTE_UNS_MAX  : natural := 2**K_BYTE_WIDTH - 1;
  constant K_WORD_UNS_MAX  : natural := 2**K_WORD_WIDTH - 1;
  -- Need to find a good way to represent these
  --constant K_DWORD_UNS_MAX : natural := 2**K_DWORD_WIDTH - 1;
  --constant K_QWORD_UNS_MAX : natural := 2**K_QWORD_WIDTH - 1;

  constant K_BYTE_SGN_MAX  : natural := 2**(K_BYTE_WIDTH-1) - 1;
  constant K_WORD_SGN_MAX  : natural := 2**(K_WORD_WIDTH-1) - 1;
  -- Need to find a good way to represent these
  --constant K_DWORD_SGN_MAX : natural := 2**(K_DWORD_WIDTH-1) - 1;
  --constant K_QWORD_SGN_MAX : natural := 2**(K_QWORD_WIDTH-1) - 1;

  type t_byte_arr  is array (natural range <>) of t_byte;
  type t_word_arr  is array (natural range <>) of t_word;
  type t_dword_arr is array (natural range <>) of t_dword;
  type t_qword_arr is array (natural range <>) of t_qword;

  type t_byte_uns_arr  is array (natural range <>) of t_byte_uns;
  type t_word_uns_arr  is array (natural range <>) of t_word_uns;
  type t_dword_uns_arr is array (natural range <>) of t_dword_uns;
  type t_qword_uns_arr is array (natural range <>) of t_qword_uns;

  type t_byte_sgn_arr  is array (natural range <>) of t_byte_sgn;
  type t_word_sgn_arr  is array (natural range <>) of t_word_sgn;
  type t_dword_sgn_arr is array (natural range <>) of t_dword_sgn;
  type t_qword_sgn_arr is array (natural range <>) of t_qword_sgn;

  type t_slv_arr is array (natural range <>) of std_logic_vector;
  type t_uns_arr is array (natural range <>) of unsigned;
  type t_sgn_arr is array (natural range <>) of signed;

  type t_int_array is array (natural range <>) of integer;
  type t_nat_array is array (natural range <>) of natural;
  type t_pos_array is array (natural range <>) of positive;
  type t_time_arr  is array (natural range <>) of time;

  type t_byte_arr_2d  is array (natural range <>) of t_byte_arr;
  type t_word_arr_2d  is array (natural range <>) of t_word_arr;
  type t_dword_arr_2d is array (natural range <>) of t_dword_arr;
  type t_qword_arr_2d is array (natural range <>) of t_qword_arr;

  type t_byte_uns_arr_2d  is array (natural range <>) of t_byte_uns_arr;
  type t_word_uns_arr_2d  is array (natural range <>) of t_word_uns_arr;
  type t_dword_uns_arr_2d is array (natural range <>) of t_dword_uns_arr;
  type t_qword_uns_arr_2d is array (natural range <>) of t_qword_uns_arr;

  type t_byte_sgn_arr_2d  is array (natural range <>) of t_byte_sgn_arr;
  type t_word_sgn_arr_2d  is array (natural range <>) of t_word_sgn_arr;
  type t_dword_sgn_arr_2d is array (natural range <>) of t_dword_sgn_arr;
  type t_qword_sgn_arr_2d is array (natural range <>) of t_qword_sgn_arr;

  type t_slv_arr_2d is array (natural range <>) of t_slv_arr;
  type t_uns_arr_2d is array (natural range <>) of t_uns_arr;
  type t_sgn_arr_2d is array (natural range <>) of t_sgn_arr;

  type t_int_array_2d is array (natural range <>) of t_int_array;
  type t_nat_array_2d is array (natural range <>) of t_nat_array;
  type t_pos_array_2d is array (natural range <>) of t_pos_array;
  type t_time_arr_2d  is array (natural range <>) of t_time_arr;

  function f_pad (
    slv_in : std_logic_vector;
    width  : natural
  ) return std_logic_vector;

  function f_slv_to_arr (
    slv        : std_logic_vector;
    elem_width : natural
  ) return t_slv_arr;

  function f_slv_to_byte_arr (
    slv : std_logic_vector
  ) return t_byte_arr;

  function f_slv_to_word_arr (
    slv : std_logic_vector
  ) return t_word_arr;

  function f_slv_to_dword_arr (
    slv : std_logic_vector
  ) return t_dword_arr;

  function f_slv_to_qword_arr (
    slv : std_logic_vector
  ) return t_qword_arr;

  function f_count_ones_slv (
    slv : std_logic_vector
  ) return natural;

  function f_count_ones_uns (
    uns : unsigned
  ) return natural;

  function f_count_ones_sgn (
    sgn : signed
  ) return natural;

end package common_pkg;

package body common_pkg is

  function f_pad (
    slv_in : std_logic_vector;
    width  : natural
  ) return std_logic_vector is
    variable slv_out : std_logic_vector(width-1 downto 0) := (others => '0');
  begin
    if(width >= slv_in'length) then
      slv_out(slv_in'length-1 downto 0) := slv_in;
    else
      slv_out := slv_in(width-1 downto 0);
    end if;

    return slv_out;
  end function f_pad;

  function f_slv_to_arr (
    slv        : std_logic_vector;
    elem_width : natural
  ) return t_slv_arr is
    constant K_NUM_ELEMS : natural := integer(ceil(real(slv'length)/real(elem_width)));

    variable pad : std_logic_vector(K_NUM_ELEMS*elem_width-1 downto 0)  := f_pad(slv, K_NUM_ELEMS*elem_width);
    variable arr : t_slv_arr(0 to K_NUM_ELEMS-1)(elem_width-1 downto 0) := (others => (others => '0'));
  begin
    for i in 0 to K_NUM_ELEMS-1 loop
      arr(i) := pad((i+1)*elem_width-1 downto i*elem_width);
    end loop;
    
    return arr;
  end function f_slv_to_arr;

  function f_slv_to_byte_arr (
    slv : std_logic_vector
  ) return t_byte_arr is
    constant K_SLV_ARR : t_slv_arr(open)(K_BYTE_WIDTH-1 downto 0) := f_slv_to_arr(slv, K_BYTE_WIDTH);
  begin
    return t_byte_arr(K_SLV_ARR);
  end function f_slv_to_byte_arr;

  function f_slv_to_word_arr (
    slv : std_logic_vector
  ) return t_word_arr is
    constant K_SLV_ARR : t_slv_arr(open)(K_WORD_WIDTH-1 downto 0) := f_slv_to_arr(slv, K_WORD_WIDTH);
  begin
    return t_word_arr(K_SLV_ARR);
  end function f_slv_to_word_arr;

  function f_slv_to_dword_arr (
    slv : std_logic_vector
  ) return t_dword_arr is
    constant K_SLV_ARR : t_slv_arr(open)(K_DWORD_WIDTH-1 downto 0) := f_slv_to_arr(slv, K_DWORD_WIDTH);
  begin
    return t_dword_arr(K_SLV_ARR);
  end function f_slv_to_dword_arr;

  function f_slv_to_qword_arr (
    slv : std_logic_vector
  ) return t_qword_arr is
    constant K_SLV_ARR : t_slv_arr(open)(K_QWORD_WIDTH-1 downto 0) := f_slv_to_arr(slv, K_QWORD_WIDTH);
  begin
    return t_qword_arr(K_SLV_ARR);
  end function f_slv_to_qword_arr;

  function f_count_ones_slv (
    slv : std_logic_vector
  ) return natural is
    variable count : natural := 0;
  begin
    for i in slv'range loop
      if(slv(i) = '1') then
        count := count + 1;
      end if;
    end loop;

    return count;
  end function f_count_ones_slv;

  function f_count_ones_uns (
    uns : unsigned
  ) return natural is
  begin
    return f_count_ones_slv(std_logic_vector(uns));
  end function f_count_ones_uns;

  function f_count_ones_sgn (
    sgn : signed
  ) return natural is
  begin
    return f_count_ones_slv(std_logic_vector(sgn));
  end function f_count_ones_sgn;

end package body common_pkg;
