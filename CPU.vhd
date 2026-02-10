-- Include libraries
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;


entity CPU is
    port (
        clk : in std_logic; -- clock
        reset : in std_logic -- asynchronous reset
    );
end entity CPU;


architecture behavior of CPU is
    
    -- initialize our OP Codes for each instruction
    -- D types
    constant op_LDUR : std_logic_vector(10 downto 0) := "11111000010";
    constant op_STUR : std_logic_vector(10 downto 0) := "11111000000";

    -- R Types
    constant op_ADD  : std_logic_vector(10 downto 0) := "10001011000";
    constant op_SUB  : std_logic_vector(10 downto 0) := "11001011000";
    constant op_ORR  : std_logic_vector(10 downto 0) := "10101010000";
    constant op_AND  : std_logic_vector(10 downto 0) := "10001010000";

    -- CB/B Types
    constant op_CBZ  : std_logic_vector(10 downto 0) := "10110100000";
    constant op_B    : std_logic_vector(10 downto 0) := "00010100000";

    -- Initialize Registers and memory for data/instructions
    -- All X0-X31 registers
    type x_reg is array (0 to 31) of unsigned(63 downto 0);
    signal regs : x_reg := (others => (others => '0')); -- set all bits to zero

    -- Our RAM, i.e. data memory
    type data_memory is array (0 to 30) of unsigned(63 downto 0);
    signal data_mem : data_memory := (others => (others => '0')); 

    -- Our 64 instructions memory,32 bits each
    type instr_memory is array (0 to 63) of std_logic_vector(31 downto 0);
    signal instr_mem : instr_memory := (others => (others => '0'));

    -- Program Counter, i.e. address, make sure we have enough space for the 13 instructions
    signal pc : integer range 0 to 255 := 0;

    -- Signals so we can see on simulation
    signal instr_s      : std_logic_vector(31 downto 0) := (others => '0');
    signal opcode_s     : std_logic_vector(10 downto 0) := (others => '0');
    signal Rn_s, Rm_s   : integer := 0;
    signal Rd_s, Rt_s   : integer := 0;
    signal imm9_s       : integer := 0;
    signal imm19_s      : integer := 0;
    signal imm26_s      : integer := 0;
    signal result_s     : unsigned(63 downto 0) := (others => '0');
    signal indexx_s     : integer := 0;
    signal pc_next_s    : integer := 0;

begin
    -- Beginning of single cycle Cpu
    process(clk, reset) 

        -- internal variables (real logic uses these)
        variable instr         : std_logic_vector(31 downto 0);
        variable opcode        : std_logic_vector(10 downto 0);

        -- Registers Rn, Rm, Rd, Rt for Opcodes
        variable Rn, Rm, Rd, Rt : integer;

        -- immediate variable initialization
        variable imm_9signed   : signed(8 downto 0);
        variable imm_19signed  : signed(18 downto 0);
        variable imm_26signed  : signed(25 downto 0);
        variable imm_9         : integer;
        variable imm_19        : integer;
        variable imm_26        : integer;

        -- ALU output and mem index
        variable result        : unsigned(63 downto 0);
        variable indexx        : integer;

        -- PC next address
        variable pc_next       : integer;
        
    begin
        if reset = '1' then  -- asynchronous reset
            pc       <= 0;
            regs     <= (others => (others => '0'));
            data_mem <= (others => (others => '0'));

            -- initialize instruction memory
            instr_mem(0)  <= x"F8400142"; -- LDUR X2, [X10]
            instr_mem(1)  <= x"F8401143"; -- LDUR X3, [X10,#1]
            instr_mem(2)  <= x"CB020064"; -- SUB  X4, X3, X2
            instr_mem(3)  <= x"8B020065"; -- ADD  X5, X3, X2
            instr_mem(4)  <= x"B4000041"; -- CBZ  X1, #2
            instr_mem(5)  <= x"B4000040"; -- CBZ  X0, #2
            instr_mem(6)  <= x"F8400142"; -- LDUR X2, [X10]
            instr_mem(7)  <= x"AA030046"; -- ORR  X6, X2, X3
            instr_mem(8)  <= x"8A030047"; -- AND  X7, X2, X3
            instr_mem(9)  <= x"F80010E4"; -- STUR X4, [X7,#1]
            instr_mem(10) <= x"14000003"; -- B #2
            instr_mem(11) <= x"F8401143"; -- LDUR X3, [X10,#1]
            instr_mem(12) <= x"8B010008"; -- ADD  X8, X0, X1";

            -- clear observable signals
            instr_s   <= (others => '0');
            opcode_s  <= (others => '0');
            Rn_s      <= 0;
            Rm_s      <= 0;
            Rd_s      <= 0;
            Rt_s      <= 0;
            imm9_s    <= 0;
            imm19_s   <= 0;
            imm26_s   <= 0;
            result_s  <= (others => '0');
            indexx_s  <= 0;
            pc_next_s <= 0;

        elsif rising_edge(clk) then
                
            -- PC points to next instruction
            pc_next := pc + 4;

            -- Get instruction from the memory
            instr  := instr_mem(pc / 4);
            opcode := instr(31 downto 21); -- reads opcode (first 11 bits)
        
            -- If opcode is R-type
            if opcode = op_ADD or opcode = op_SUB or opcode = op_ORR or opcode = op_AND then
                -- Put bits in corresponding positions
                Rm := to_integer(unsigned(instr(20 downto 16))); 
                Rn := to_integer(unsigned(instr(9 downto 5))); 
                Rd := to_integer(unsigned(instr(4 downto 0))); 

                if opcode = op_ADD then
                    result := regs(Rn) + regs(Rm);   -- Add registers
                elsif opcode = op_SUB then
                    result := regs(Rn) - regs(Rm);   -- Sub registers
                elsif opcode = op_AND then
                    result := regs(Rn) and regs(Rm); -- AND registers
                else  -- op_ORR
                    result := regs(Rn) or regs(Rm);  -- OR registers 
                end if; 
                regs(Rd) <= result; -- write result to destination register
            
            -- If opcode is D-type, LDUR
            elsif opcode = op_LDUR then
                imm_9signed := signed(instr(20 downto 12)); -- bits 20 to 12
                imm_9       := to_integer(imm_9signed);     -- signed -> int

                Rn := to_integer(unsigned(instr(9 downto 5)));
                Rt := to_integer(unsigned(instr(4 downto 0)));

                indexx := to_integer(unsigned(regs(Rn)(4 downto 0))) + imm_9;

                if indexx < 0 then
                    indexx := 0;
                elsif indexx > 30 then
                    indexx := 30;
                end if;
                
                -- Load data memory into Rt
                regs(Rt) <= data_mem(indexx);

            -- If opcode is D-type, STUR
            elsif opcode = op_STUR then
                -- Same as LDUR, but store
                imm_9signed := signed(instr(20 downto 12));
                imm_9       := to_integer(imm_9signed);

                Rn := to_integer(unsigned(instr(9 downto 5)));
                Rt := to_integer(unsigned(instr(4 downto 0)));

                indexx := to_integer(unsigned(regs(Rn)(4 downto 0))) + imm_9;

                if indexx < 0 then
                    indexx := 0;
                elsif indexx > 30 then
                    indexx := 30;
                end if;

                -- Store the register into memory
                data_mem(indexx) <= regs(Rt);

            -- Compare and branch on zero
            elsif opcode = op_CBZ then
                Rt          := to_integer(unsigned(instr(4 downto 0))); 
                imm_19signed := signed(instr(23 downto 5));
                imm_19       := to_integer(imm_19signed);

                if regs(Rt) = 0 then
                    pc_next := pc + 4 + (imm_19 * 4);
                end if;

            -- Unconditional branch
            elsif opcode = op_B then
                imm_26signed := signed(instr(25 downto 0));
                imm_26       := to_integer(imm_26signed);
                pc_next      := pc + 4 + (imm_26 * 4);
            
            else
                null; 
            end if; 

            -- bound check PC and update
            if pc_next < 0 then
                pc <= 0;
            elsif pc_next > 63 * 4 then -- last address
                pc <= 63 * 4;
            else
                pc <= pc_next; 
            end if;

            -- Update the final results so we can see on simulation
            instr_s   <= instr;
            opcode_s  <= opcode;
            Rn_s      <= Rn;
            Rm_s      <= Rm;
            Rd_s      <= Rd;
            Rt_s      <= Rt;
            imm9_s    <= imm_9;
            imm19_s   <= imm_19;
            imm26_s   <= imm_26;
            result_s  <= result;
            indexx_s  <= indexx;
            pc_next_s <= pc_next;

        end if;  -- reset / rising_edge
    end process;

end architecture behavior;
