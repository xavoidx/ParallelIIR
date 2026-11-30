library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use work.Parallel_IIR.all;

entity block_controller is
    generic ( 
        BITS : positive;
        L : positive;
        P : positive;  
    );
    port (
        clk, rst_n, en, start : in std_logic;
        cmd : out cmd_t;
        busy : out std_logic;

        BW_busy : in std_logic_vector(P-1 downto 0);
        BW_q_entry : out data_vec_t (0 to P-1)(BITS-1 downto 0); 
        BW_q_exit : in data_vec_t (0 to P-1)(BITS-1 downto 0); 
        BW_q_ok : in std_logic_vector(P-1 downto 0);

        BW_rp_entry : out data_vec_t (0 to P-1)(BITS-1 downto 0); 
        BW_out_valid : in std_logic_vector(P-1 downto 0);
        BW_out_last : in std_logic_vector(P-1 downto 0)
    );
end entity;

architecture behavioral of block_controller is
    signal state_n, state_r : controller_state_t := NONE;
    signal count_n, count_r : integer := 0;
    signal q_ok, busy, out_valid, out_last : std_logic;
    signal s_last_n, s_last_r : unsigned(BITS-1 downto 0) := (others => '0');
    signal s_chain_r, s_chain_n : data_vec_t(0 to P-1)(BITS-1 downto 0);
begin
    q_ok <= (and BW_q_ok); 
    busy <= (and BW_busy);
    out_valid <= (and out_valid);
    out_last <= (and out_last);

    process(all) begin
        state_n <= state_r;
        count_n <= count_r;
        s_chain_n <= s_chain_r;
        s_last_n <= s_last_r;
        cmd <= NONE;
        done <= '1';
        case state_r is
            when DONE_WAIT =>
                state_n <= LOAD_START when
                    BW_busy = '0' and start = '1';
                else DONE_WAIT;
                done <= '0';
            when LOAD_START =>
                state_n <= LOAD_WAIT when
                    BW_busy = '1';
                else LOAD_START;
                cmd <= LOAD;
            when LOAD_WAIT => 
                state_n <= BUILD_START when
                    BW_busy = '0';
                else LOAD_WAIT;
            when BUILD_START =>
                state_n <= BUILD_WAIT when
                    BW_busy = '1';
                else BUILD_START;
                cmd <= BUILD;
            when BUILD_WAIT =>
                state_n <= CHAIN when
                    BW_busy = '0';
                else BUILD_WAIT;
                count_n <= 0;
            when CHAIN_ISSUE =>
                BW_q_entry(count_r) <= s_chain_r(count_r - 1);
                    state_n <= CHAIN_WAIT;
            when CHAIN_WAIT =>
                count_n <= count_r + 1 when count_r < P - 1 else count_r;
                BW_q_entry(count_r) <= s_last_r when count_r = 0 else s_chain_r(count_r - 1);
                    
                if BW_q_ok(count_r) = '1' then
                    if count_r = P - 1 then
                        state_n <= REPLAY_START;
                        s_last_n <= BW_q_exit(count_r);
                    else
                        s_chain_n(count_r) <= BW_q_exit(count_r);
                        state_n <= CHAIN_ISSUE;
                end if;
            when REPLAY_START =>
                cmd <= REPLAY;
                BW_rp_entry <= s_chain_r;
                state_n <= REPLAY_WAIT when
                    BW_busy = '1';
                else REPLAY_START;
            when REPLAY_WAIT =>
                cmd <= NONE;
                state_n <= DONE_WAIT when
                    BW_busy = '0';
                else REPLAY_START;
        end case;

    end process;

    process(clk) begin
        if(rising_edge(clk)) then
            if rst_n = '0' then
                --RESET LOGIC
            elsif en = '1' then
                state_r <= state_n;
                count_r <= count_n;
            end if;

        end if;
    end process