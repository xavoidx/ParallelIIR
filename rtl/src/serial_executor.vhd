library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use work.Parallel_IIR.all;

entity serial_executor is
    generic (
        A, Dlog2, p : positive;
        BITS : positive 
    );
    port (
        clk : in std_logic;
        s_entry : in unsigned(BITS-1 downto 0); 
        x_in : in unsigned(BITS-1 downto 0); 
        in_valid : in std_logic;
        ld, en, rst_n : in std_logic;
        s_out : out unsigned(BITS-1 downto 0) := (others => '0'); 
        r : out unsigned(Dlog2-1 downto 0);
        out_valid: out std_logic := '0';
        tag_in: in SE_tag;
        tag_out: out SE_tag := (others => '0')
    );
end entity;

architecture rtl of serial_executor is
    signal acc : unsigned(BITS-1 downto 0);
    signal c : unsigned(BITS+Dlog2-1 downto 0);
    signal c_valid : std_logic := '0';
    signal tag_d : SE_tag := (others => '0');
    constant D : positive := 2**Dlog2; 
    constant m : positive := D - A;
begin
    process(clk) 
        variable num : unsigned(BITS+Dlog2-1 downto 0);
    begin
        if(rising_edge(clk)) then
            if rst_n = '0' then
                acc <= (others => '0');
                out_valid <= '0';
                tag_out <= (others => '0');
            else
                if en = '1' then
                    if ld = '1' then
                        acc <= s_entry;
                        out_valid <= '0';
                        tag_out <= (others => '0');
                    else    
                        c <= to_unsigned(m, Dlog2) * x_in + to_unsigned(p, Dlog2);
                        c_valid <= in_valid;
                        tag_d <= tag_in;
                        if c_valid = '1' then
                            num := to_unsigned(A, Dlog2) * acc + c;
                            acc <= shift_right(num, Dlog2)(BITS-1 downto 0);
                            r <= num(Dlog2-1 downto 0);
                            out_valid <= '1';
                            tag_out <= tag_d;
                        else
                            out_valid <= '0';
                            tag_out <= (others => '0');
                        end if;
                    end if;
                else
                    out_valid <= '0';
                    tag_out <= (others => '0');
                end if;
            end if;
        end if;
    end process;
    s_out <= acc;
end architecture rtl;