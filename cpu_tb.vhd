library ieee;
use ieee.std_logic_1164.all;

entity cpu_tb is
end entity;

architecture behavior of cpu_tb is
    -- Create our internal testbench signals that will "connect" to CPU.vhd
    signal clk   : std_logic := '0';
    signal reset : std_logic := '1';

   -- Add our inputs from CPU
    component CPU is
        port (
            clk   : in std_logic;
            reset : in std_logic
        );
    end component;

begin
    -- Use Unit under test which puts our code into the simulation
    uut: CPU
        port map (
            clk   => clk,
            reset => reset
        );

    -- Toggle the clock ever 5 ns
    clk_process : process
    begin
        while now < 200 ns loop -- makes our sim 200ns long
            clk <= '0';
            wait for 5 ns;
            clk <= '1';
            wait for 5 ns;
        end loop;
        wait;
    end process;

    -- Start Reset at 1, then set to 0 to see if it works properly
    reset_process : process
    begin
        reset <= '1';
        wait for 10 ns;
        reset <= '0';
        wait;
    end process;

    -- End our simulation 
    end_sim : process
    begin  
        wait for 200 ns;
        report "Simulation has ended (200ns total)";
        wait;
    end process;

end architecture;
