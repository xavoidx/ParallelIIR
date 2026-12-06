library IEEE;
use IEEE.numeric_std.all;
use IEEE.std_logic_1164.all;
use work.Parallel_IIR.all; 

entity top_unrolled is
    generic (
        L, H : positive;
        BITS : positive;
        A, D, P : positive --P is unrolling factor
    );
    port (
        data_in : in data_vec_t (0 to P-1)(BITS-1 downto 0); 
        in_valid : in std_logic;
        in_ready : out std_logic; 
        data_out : out data_vec_t (0 to P-1)(BITS-1 downto 0); 
        out_valid : out std_logic;
        busy : out std_logic;
        rst_n, en : in std_logic; 
        clk : in std_logic
    );
end entity;

architecture rtl of top_unrolled is
    constant Dlog2 : integer := clog2(D);
    constant rho : integer := D / 2;
    constant m : natural := D - A;
    type c_vec is array (0 to P-1) of unsigned(BITS + Dlog2-1 downto 0);
    
    signal acc_n, acc_r : data_vec_t(0 to P-1)(BITS-1 downto 0) := (others => (others => '0')); 
    signal c : c_vec := (others => (others => '0'));
begin
    data_out <= acc_r;
    in_ready <= '1';
    SE_gen : for i in 1 to P-1 generate
        c(i) <= to_unsigned(m, Dlog2) * data_in(i) + to_unsigned(rho, Dlog2);
        acc_n(i) <= shift_right(to_unsigned(A, Dlog2) * acc_n(i-1) + c(i), Dlog2)(BITS-1 downto 0);
    end generate;
        c(0) <= to_unsigned(m, Dlog2) * data_in(0) + to_unsigned(rho, Dlog2);
        acc_n(0) <= shift_right(to_unsigned(A, Dlog2) * acc_r(P-1) + c(0), Dlog2)(BITS-1 downto 0);

    process(clk) begin
        if(rising_edge(clk)) then
            if rst_n = '0' then
                acc_r <= (others => (others => '0'));
                out_valid <= '0';
            else
                if en = '1' then
                    acc_r <= acc_n when in_valid = '1' else acc_r;
                    out_valid <= in_valid;  
                end if;
            end if;
        end if;
    end process;
    
end architecture rtl;