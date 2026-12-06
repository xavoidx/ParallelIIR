library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use IEEE.math_real.all;
use std.textio.all;
use std.env.all;
use work.Parallel_IIR.all;

entity top_tb is
    generic (
        P : positive := 4;
        L : positive := 64;
        H : positive := 63;
        BITS : positive := 8;
        A : positive := 61;
        D : positive := 64;
        IN_FILE : string := "../simulation/vectors/top_in.txt";
        EXP_FILE : string := "../simulation/vectors/top_exp.txt";
        VALID_PCT : natural := 100;
        SEED : positive := 1;
        TIMEOUT_CYCLES : positive := 2000000;
        DUT : string := "parallel"
    );
end entity;

architecture sim of top_tb is
    constant T : time := 10 ns;
    signal clk : std_logic := '0';
    signal rst_n : std_logic := '0';
    signal en : std_logic := '1';
    signal data_in : data_vec_t(0 to P-1)(BITS-1 downto 0) := (others => (others => '0'));
    signal in_valid : std_logic := '0';
    signal in_ready : std_logic;
    signal data_out : data_vec_t(0 to P-1)(BITS-1 downto 0);
    signal out_valid : std_logic;
    signal busy : std_logic;
    signal beats_in, beats_out, errors, cycles : natural := 0;
    signal src_done : boolean := false;
    signal first_in_cycle : natural := 0;
begin
    clk <= not clk after T / 2;

    assert DUT = "parallel" or DUT = "unrolled"
        report "DUT generic must be ""parallel"" or ""unrolled""" severity failure;

    dut_parallel : if DUT = "parallel" generate
        u_dut : entity work.top(rtl)
            generic map (
                L => L, H => H, BITS => BITS, A => A, D => D, P => P
            )
            port map (
                data_in => data_in, in_valid => in_valid, in_ready => in_ready,
                data_out => data_out, out_valid => out_valid, busy => busy,
                rst_n => rst_n, en => en, clk => clk
            );
    end generate;

    dut_unrolled : if DUT = "unrolled" generate
        u_dut : entity work.top_unrolled(rtl)
            generic map (
                L => L, H => H, BITS => BITS, A => A, D => D, P => P
            )
            port map (
                data_in => data_in, in_valid => in_valid, in_ready => in_ready,
                data_out => data_out, out_valid => out_valid, busy => busy,
                rst_n => rst_n, en => en, clk => clk
            );
    end generate;

    reset : process begin
        rst_n <= '0';
        for i in 1 to 4 loop
            wait until rising_edge(clk);
        end loop;
        rst_n <= '1';
        wait;
    end process;

    source : process
        file f : text open read_mode is IN_FILE;
        variable ln : line;
        variable v : integer;
        variable s1, s2 : positive := SEED;
        variable r : real;
        variable presenting : boolean := false;
        variable n : natural := 0;
    begin
        in_valid <= '0';
        wait until rst_n = '1';
        loop
            wait until rising_edge(clk);
            if presenting and in_ready = '1' then
                if n = 0 then
                    first_in_cycle <= cycles;
                end if;
                n := n + 1;
                beats_in <= n;
                presenting := false;
            end if;
            if not presenting then
                if endfile(f) then
                    src_done <= true;
                else
                    uniform(s1, s2, r);
                    if r * 100.0 < real(VALID_PCT) then
                        readline(f, ln);
                        for i in 0 to P-1 loop
                            read(ln, v);
                            data_in(i) <= to_unsigned(v, BITS);
                        end loop;
                        presenting := true;
                    end if;
                end if;
            end if;
            in_valid <= '1' when presenting else '0';
        end loop;
    end process;

    sink : process
        file f : text open read_mode is EXP_FILE;
        variable ln : line;
        variable v : integer;
        variable n, errs : natural := 0;
        variable first_out, first_end, last_end : natural := 0;
        variable groups : natural := 0;
        variable thr_run, thr_steady : real := 0.0;
    begin
        wait until rst_n = '1';
        while not endfile(f) loop
            wait until rising_edge(clk);
            if out_valid = '1' then
                readline(f, ln);
                for i in 0 to P-1 loop
                    read(ln, v);
                    if to_integer(data_out(i)) /= v then
                        errs := errs + 1;
                        if errs <= 20 then
                            report "MISMATCH beat " & integer'image(n) & " lane " & integer'image(i) &
                                " got " & integer'image(to_integer(data_out(i))) &
                                " exp " & integer'image(v) severity error;
                        end if;
                    end if;
                end loop;
                if n = 0 then
                    first_out := cycles;
                end if;
                if n mod L = L - 1 then
                    groups := groups + 1;
                    if groups = 1 then
                        first_end := cycles;
                    end if;
                    last_end := cycles;
                end if;
                n := n + 1;
                beats_out <= n;
                errors <= errs;
            end if;
        end loop;
        wait until rising_edge(clk);
        thr_run := real(P * n) / real(cycles);
        if groups >= 2 and last_end > first_end then
            thr_steady := real(P * L * (groups - 1)) / real(last_end - first_end);
        end if;
        report "THROUGHPUT " & DUT & " P=" & integer'image(P) & " L=" & integer'image(L) &
            " H=" & integer'image(H) & ": " & to_string(thr_run, "%.3f") & " samples/cycle whole run, " &
            to_string(thr_steady, "%.3f") & " steady state, latency " &
            integer'image(first_out - first_in_cycle) & " cycles";
        if errs = 0 then
            report "PASS: " & integer'image(n) & " output beats bit-exact, " &
                integer'image(cycles) & " cycles";
        else
            report "FAIL: " & integer'image(errs) & " lane mismatches over " &
                integer'image(n) & " beats" severity error;
        end if;
        finish;
    end process;

    watchdog : process(clk) begin
        if rising_edge(clk) then
            cycles <= cycles + 1;
            if cycles = TIMEOUT_CYCLES then
                report "TIMEOUT: in beats " & integer'image(beats_in) & ", out beats " &
                    integer'image(beats_out) severity failure;
            end if;
        end if;
    end process;
end architecture;
