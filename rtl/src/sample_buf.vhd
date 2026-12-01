library IEEE;
use IEEE.std_logic_1164.all;
use work.Parallel_IIR.all;
use IEEE.numeric_std.all;

entity sample_buf is
    generic (
        DEPTH : positive;
        DATA_WIDTH : positive
    );
    port (
        clk, we, en : in std_logic;
        waddr : in unsigned(clog2(DEPTH)-1 downto 0); 
        wdata : in unsigned(DATA_WIDTH-1 downto 0);
        raddr : in unsigned(clog2(DEPTH)-1 downto 0);
        raddr_valid : in std_logic;
        rdata : out unsigned(DATA_WIDTH-1 downto 0);
        rdata_valid : out std_logic; 
        tag_in : in SE_tag;
        tag_out : out SE_tag
    );
end entity;

architecture rtl of sample_buf is
    type ram_t is array (0 to DEPTH-1) 
        of unsigned(DATA_WIDTH-1 downto 0);
    signal ram : ram_t := (others => (others => '0'));
    attribute ram_style : string;
    attribute ram_style of ram : signal is "block";
    signal r0, r1 : unsigned(DATA_WIDTH-1 downto 0);
    signal tag_d : SE_tag := (others => '0');
    signal valid_d : std_logic := '0';
begin
    process(clk) begin
        if rising_edge(clk) then
            if we = '1' then 
                ram(to_integer(waddr)) <= wdata;
                tag_d <= (others => '0');
                valid_d <= '0';
                tag_out <= (others => '0');
                rdata_valid <= '0';
            end if;
            if en = '1' then
                tag_out <= tag_d;
                r1 <= r0;
                rdata_valid <= valid_d; 
                if raddr_valid = '1' then
                    tag_d <= tag_in;
                    r0 <= ram(to_integer(raddr));
                    valid_d <= raddr_valid;
                end if;
            else 
                tag_out <= (others => '0');
            end if;
        end if;
    end process;
    rdata <= r1;
end architecture;
