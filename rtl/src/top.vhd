library IEEE;
use IEEE.numeric_std.all;
use IEEE.std_logic_1164;
use work.Parallel_IIR.all; 

entity top is
    generic (
        L, H : positive;
        BITS : positive;
        A, D, p : positive;
        RD_LAT : positive
    );
    port (
        data_in : in data_vec_t (0 to P-1)(BITS-1 downto 0); 
        in_valid : in std_logic;
        full, in_ready : out std_logic; 
        data_out : out data_vec_t (0 to P-1)(BITS-1 downto 0); 
        out_valid : out std_logic;
        done : out std_logic;
        rst_n, en : in std_logic; 
        clk : in std_logic
    );
end entity;

architecture rtl of top is
    signal BW_cmd : cmd_t;
    signal BW_busy, load_ready : std_logic_vector(P-1 downto 0);
    signal BW_q_entry, BW_q_exit, BW_rp_entry : data_vec_t (0 to P-1)(BITS-1 downto 0); 
    signal BW_q_ok, BW_out_valid, BW_out_last : std_logic_vector(P-1 downto 0);

begin
    workers : for i in (0 to P-1) generate
    begin
        BW : entity work.block_worker(rtl)
        generic map (
            L => L, H => H, BITS => BITS, 
            A => A, D => D, p => p, RD_LAT => RD_LAT
        )
        port map (
            clk => clk, rst_n => rst_n,
            cmd => BW_cmd,
            busy => BW_busy(i);
            load_ready => load_ready(i);
            wr_L => data_in(i);
            wr_H => data_in((i-1) mod P);
            q_entry => BW_q_entry(i);
            q_exit => BW_q_exit(i);
            q_ok => BW_q_ok(i);
            out_data => data_out(i);
            rp_entry => BW_rp_entry(i);
            out_valid => BW_out_valid(i);
            out_last => BW_out_last(i);
        );
    end generate;
    
    controller : entity work.block_controller(rtl)
        generic map (
            L => L, H => H, BITS => BITS, 
            A => A, D => D, p => p, RD_LAT => RD_LAT
        )
        port map (
            cmd => BW_cmd;
            clk, rst_n, en, start : in std_logic;
            cmd : out cmd_t;
            BW_busy : in std_logic_vector(P-1 downto 0);
            BW_q_entry : out data_vec_t (0 to P-1)(BITS-1 downto 0); 
            BW_q_exit : in data_vec_t (0 to P-1)(BITS-1 downto 0); 
            BW_q_ok : in std_logic_vector(P-1 downto 0);

            BW_rp_entry : out data_vec_t (0 to P-1)(BITS-1 downto 0); 
            BW_out_valid : in std_logic_vector(P-1 downto 0);
            BW_out_last : in std_logic_vector(P-1 downto 0)
        );

    
    
end architecture rtl;