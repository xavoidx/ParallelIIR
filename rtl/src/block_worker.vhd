library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use work.Parallel_IIR.all;

entity block_worker is
    generic (
        L, H : positive;
        BITS : positive;
        A, D, p : positive
    );
    port (

        clk, rst_n : in std_logic;

        cmd : in cmd_t;
        busy : out std_logic;
        
        --Memory scheduler
        load_ready : out std_logic;
        wr_valid : in std_logic; 
        wr : in unsigned(BITS-1 downto 0);

        --MAP LOOKUP: For chaining together entry and exit states
        q_entry : in unsigned(BITS-1 downto 0);
        q_exit : out unsigned(BITS-1 downto 0);
        q_ok : out std_logic;

        --REPLAY: Serial pass through the filter
        rp_entry : in unsigned(BITS-1 downto 0);
        out_data : out unsigned(BITS-1 downto 0);
        out_valid  : out std_logic;
        out_last   : out std_logic

    );

end entity;

architecture rtl of block_worker is

    subtype data_t is unsigned(BITS-1 downto 0);

    --CONSTANTS--
    constant L_addr_width : positive := clog2(L);
    constant m : positive := D - A;
    constant R : positive := (D - 1) / m;
    constant u_width : positive := clog2(R + 1) + clog2(m); --2 Extra bits from multiplying by m

    --FSM SIGNALS--
    signal state, next_state : block_state := IDLE;
    signal addr_count_r, addr_count_n : integer range 0 to H + L := 0; 

    --BUFFER LOADING SIGNALS--
    signal Lbuf_we, Lbuf_en: std_logic := '0';
    signal Lbuf_raddr, Lbuf_waddr : unsigned(L_addr_width-1 downto 0);
    signal Lbuf_rdata : data_t; 
    signal Lbuf_tag_in, Lbuf_tag_out : SE_tag := (others => '0');
    signal Lbuf_raddr_valid, Lbuf_rdata_valid : std_logic := '0';

    --SERIAL EXECUTOR SIGNALS--
    signal SE_s_entry, SE_s_out, SE_x_in : unsigned(BITS-1 downto 0); 
    signal SE_in_valid, SE_ld, SE_en, SE_rst_n, SE_out_valid : std_logic; 
    signal SE_tag_in, SE_tag_out : SE_tag := (others => '0');
    signal SE_r : unsigned(clog2(D)-1 downto 0); 

    --TABLE BUILDING SIGNALS--
    signal l_n, l_r : data_t := (others => '0');
    signal table_ok_n, table_ok_r : std_logic := '0';
    type offset_map_t is array (0 to R-1) of unsigned(u_width-1 downto 0);
    signal offset_map_n, offset_map_r : offset_map_t := (others => (others => '0'));
    type count_map_t is array (0 to R-1) of unsigned(clog2(R + 1)-1 downto 0);
    signal count_map_n, count_map_r : count_map_t := (others => (others => '0'));
    signal b_n, b_r : data_t := (others => '0');
    signal sent_n, sent_r : std_logic := '0';

    --TABLE READ SIGNALS--
    signal q_exit_n, q_exit_r : data_t := (others => '0'); 
    signal q_ok_n, q_ok_r : std_logic := '0';

    --REPLAY SIGNALS--
    signal rp_entry_n, rp_entry_r : data_t := (others => '0'); 
    signal out_data_n, out_data_r : data_t := (others => '0');
    --RESET MAP--
    function init_table return offset_map_t is
        variable result : offset_map_t;
    begin
        for i in 1 to result'length loop
            result(i-1) := to_unsigned(m*i, result(i-1)'length);
        end loop;
        return result;
        end function; 
        
    constant RESET_MAP : offset_map_t := init_table;
    function init_count return count_map_t is
        variable result : count_map_t;
    begin
        for i in 1 to result'length loop
            result(i-1) := to_unsigned(i, result(i-1)'length);
        end loop;
        return result;
    end function;
    constant RESET_COUNT : count_map_t := init_count;

begin
    
    L_buffer : entity work.sample_buf
        generic map (
            DEPTH => L,
            DATA_WIDTH => BITS
        )
        port map (
            clk => clk,
            we => Lbuf_we,
            en => Lbuf_en,
            waddr => Lbuf_waddr, 
            raddr => Lbuf_raddr, 
            wdata => wr,
            rdata => Lbuf_rdata,
            raddr_valid => Lbuf_raddr_valid,
            rdata_valid => Lbuf_rdata_valid,
            tag_in => Lbuf_tag_in,
            tag_out => Lbuf_tag_out
        );
    
    SE : entity work.serial_executor
        generic map (
            A => A, Dlog2 => clog2(D), BITS => BITS, p => p
        )
        port map (
            clk => clk, s_entry => SE_s_entry, x_in => SE_x_in,
            in_valid => SE_in_valid, ld => SE_ld, en => SE_en, rst_n => SE_rst_n,
            s_out => SE_s_out, out_valid => SE_out_valid, r => SE_r,
            tag_in => SE_tag_in, tag_out => SE_tag_out
        );

    busy <= '1' when state /= IDLE or Lbuf_tag_out(PHASE) /= "00" or SE_tag_out(PHASE) /= "00" else '0';

    process(all)
        variable q_ok_v : boolean := false;
    begin

        --DEFAULTS--
        out_valid <= '0';
        out_last <= '0'; 
        out_data <= (others => '0');
        q_exit <= (others => '0');
        q_ok <= '0';
        load_ready <= '0';
        next_state <= state;
        addr_count_n <= addr_count_r;
        rp_entry_n <= rp_entry_r;
        sent_n <= sent_r;

        --BUFFER DEFAULTS--
        Lbuf_we <= '0'; Lbuf_en <= '0'; 
        Lbuf_raddr <= (others => '0');
        Lbuf_waddr <= (others => '0');
        Lbuf_raddr_valid <= '0';
        Lbuf_tag_in <= (others => '0');
        
        --SE DEFAULTS--
        SE_rst_n <= '0'; SE_en <= '0'; SE_ld <= '0'; SE_in_valid <= '0';
        SE_x_in <= (others => '0');
        SE_s_entry <= (others => '0');
        SE_tag_in <= (others => '0');
        
        --MAP BUILDING DEFAULTS--
        l_n <= l_r;
        offset_map_n <= offset_map_r;
        count_map_n <= count_map_r;
        table_ok_n <= table_ok_r;
        q_ok_n <= q_ok_r;

        q_ok_v := (table_ok_r = '1') and (q_entry >= l_r) and (q_entry - l_r <= R);
        q_ok_n <= '1' when q_ok_v else '0';
        q_exit_n <= (others => '0');
        if q_ok_v then
            q_exit_n <= b_r when q_entry = l_r else
                resize(count_map_r(to_integer(q_entry - l_r - 1)), b_r'length) + b_r;
        end if; 

        q_ok <= q_ok_r;
        q_exit <= q_exit_r;
        b_n <= b_r; 
        out_data_n <= out_data_r; 

        --DATA PATH--
        l_n <= SE_s_out when (SE_tag_out(PHASE) = H_PHASE) else l_r; 
        b_n <= SE_s_out when (SE_tag_out(PHASE) = L_PHASE) else b_r;

        if SE_tag_out(PHASE) = L_PHASE then
            table_lanes : for i in 0 to R-1 loop
                offset_map_n(i) <= offset_map_r(i) - m when
                    SE_r < offset_map_r(i) else offset_map_r(i); 
                count_map_n(i) <= count_map_r(i) - 1 when
                    SE_r < offset_map_r(i) else count_map_r(i);
            end loop;
            SE_en <= '1' when SE_tag_out(LAST) = '0' else '0';
            SE_rst_n <= '1';
        elsif SE_tag_out(PHASE) = REPLAY_PHASE then
            out_valid <= SE_out_valid;
            out_data <= SE_s_out;
            out_last <= SE_tag_out(LAST);
            SE_en <= '1' when SE_tag_out(LAST) = '0' else '0';
            SE_rst_n <= '1';
        end if;

        table_ok_n <= '1' when 
            SE_tag_out(PHASE) = L_PHASE and SE_tag_out(LAST) = '1';
        
        if Lbuf_tag_out(PHASE) = REPLAY_PHASE then
            SE_en <= '1';
            SE_rst_n <= '1';
            SE_in_valid <= Lbuf_rdata_valid;
            SE_tag_in <= Lbuf_tag_out; 
            SE_x_in <= Lbuf_rdata;
            Lbuf_en <= '1' when Lbuf_tag_out(LAST) = '0' else '0';
        end if;

        case state is
            when IDLE =>
                case cmd is
                    when BUILD =>
                        next_state <= BUILD_CERT;
                        addr_count_n <= 0;
                        table_ok_n <= '0';
                        sent_n <= '0';
                        l_n <= (others => '0');
                        offset_map_n <= RESET_MAP;
                        count_map_n <= RESET_COUNT;
                    when REPLAY =>
                        next_state <= REPLAY;
                        addr_count_n <= 0;
                        rp_entry_n <= rp_entry; 
                    when others => null;
                end case;

            when BUILD_CERT =>
                load_ready <= '1';
                SE_tag_in(PHASE) <= H_PHASE;
                addr_count_n <= addr_count_r + 1 when (addr_count_r < H - 1) 
                    and (wr_valid = '1') else addr_count_r;
                if addr_count_r = H - 1 and (wr_valid = '1') then
                    next_state <= BUILD_TABLE;
                    addr_count_n <= 0;
                else 
                    next_state <= BUILD_CERT;
                end if;

                SE_rst_n <= '1';
                SE_en <= '1';
                SE_in_valid <= wr_valid; 
                SE_x_in <= wr;
                
            when BUILD_TABLE =>
                load_ready <= not sent_r;
                SE_en <= '1';
                SE_in_valid <= wr_valid; 
                SE_rst_n <= '1';
                SE_x_in <= wr;
                SE_tag_in(PHASE) <= L_PHASE;

                addr_count_n <= addr_count_r + 1 when (addr_count_r < L - 1)
                    and (wr_valid = '1') else addr_count_r;
                Lbuf_en <= '1';
                Lbuf_we <= wr_valid;
                Lbuf_waddr <= to_unsigned(addr_count_r, L_addr_width);

                if addr_count_r = L - 1 and wr_valid = '1' then
                    SE_tag_in(LAST) <= '1';
                    sent_n <= '1';
                end if;
                if SE_tag_out(PHASE) = L_PHASE and SE_tag_out(LAST) = '1' then
                    addr_count_n <= 0;
                    next_state <= IDLE;
                end if;

            when REPLAY =>

                Lbuf_en <= '1';
                Lbuf_raddr <= to_unsigned(addr_count_r, L_addr_width);
                Lbuf_raddr_valid <= '1';
                
                addr_count_n <= addr_count_r + 1 when addr_count_r < L - 1 else addr_count_r;  
                Lbuf_tag_in(PHASE) <= REPLAY_PHASE;
                if addr_count_r = L - 1 then
                    next_state <= IDLE;
                    Lbuf_tag_in(LAST) <= '1';
                else 
                    next_state <= REPLAY;
                    Lbuf_tag_in(LAST) <= '0';
                end if;

                SE_rst_n <= '1';
                if addr_count_r = 0 then
                    SE_s_entry <= rp_entry_r; 
                    SE_ld <= '1';
                    SE_en <= '1';
                end if;                    
            when others => next_state <= IDLE; 
        end case;
    end process;

    process(clk) begin
        if(rising_edge(clk)) then
            if rst_n = '0' then
                --Reset logic
            else
                state <= next_state;
                addr_count_r <= addr_count_n;
                offset_map_r <= offset_map_n;
                count_map_r <= count_map_n;
                table_ok_r <= table_ok_n;
                l_r <= l_n;
                q_exit_r <= q_exit_n;
                q_ok_r <= q_ok_n;
                b_r <= b_n;
                rp_entry_r <= rp_entry_n;
                sent_r <= sent_n;
                out_data_r <= out_data_n;
            end if;
        end if; 
    end process;
    
end architecture rtl;
