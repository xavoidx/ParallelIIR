library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use work.Parallel_IIR.all;

entity block_controller is
    generic (
        BITS : positive;
        L : positive;
        P : positive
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

architecture rtl of block_controller is
    signal state_n, state_r : controller_state_t := IDLE;
    signal count_n, count_r : integer range 0 to P-1 := 0;
    signal all_busy, none_busy : std_logic;
    signal s_last_n, s_last_r : unsigned(BITS-1 downto 0) := (others => '0');
    signal s_entry_r, s_entry_n : data_vec_t(0 to P-1)(BITS-1 downto 0) := (others => (others => '0'));
begin
    all_busy <= and BW_busy;
    none_busy <= not (or BW_busy);
    busy <= '1' when state_r /= IDLE else '0';
    BW_rp_entry <= s_entry_r;

    process(all) begin
        state_n <= state_r;
        count_n <= count_r;
        s_entry_n <= s_entry_r;
        s_last_n <= s_last_r;
        cmd <= NONE;
        BW_q_entry <= (others => (others => '0'));

        if state_r = CHAIN_ISSUE or state_r = CHAIN_WAIT then
            BW_q_entry(count_r) <= s_entry_r(count_r);
        end if;

        case state_r is
            when IDLE =>
                state_n <= BUILD_START when
                    none_busy = '1' and start = '1'
                else IDLE;
            when BUILD_START =>
                state_n <= BUILD_WAIT when
                    all_busy = '1'
                else BUILD_START;
                cmd <= BUILD;
            when BUILD_WAIT =>
                state_n <= CHAIN_ISSUE when
                    none_busy = '1'
                else BUILD_WAIT;
                count_n <= 0;
                s_entry_n(0) <= s_last_r;
            when CHAIN_ISSUE =>
                state_n <= CHAIN_WAIT;
            when CHAIN_WAIT =>
                if count_r = P - 1 then
                    state_n <= REPLAY_START;
                    s_last_n <= BW_q_exit(count_r);
                else
                    s_entry_n(count_r + 1) <= BW_q_exit(count_r);
                    count_n <= count_r + 1;
                    state_n <= CHAIN_ISSUE;
                end if;
            when REPLAY_START =>
                cmd <= REPLAY;
                state_n <= REPLAY_WAIT when
                    all_busy = '1'
                else REPLAY_START;
            when REPLAY_WAIT =>
                state_n <= IDLE when
                    none_busy = '1'
                else REPLAY_WAIT;
        end case;

    end process;

    process(clk) begin
        if(rising_edge(clk)) then
            if rst_n = '0' then
                state_r <= IDLE;
                count_r <= 0;
                s_entry_r <= (others => (others => '0'));
                s_last_r <= (others => '0');
            elsif en = '1' then
                assert state_r /= CHAIN_WAIT or BW_q_ok(count_r) = '1'
                    report "chain lookup missed" severity failure;
                state_r <= state_n;
                count_r <= count_n;
                s_entry_r <= s_entry_n;
                s_last_r <= s_last_n;
            end if;

        end if;
    end process;
end architecture;
