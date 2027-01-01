#============================================================================
#  Timing constraints for the VAXstation 4000 core.
#
#  sys/sys_top.sdc already creates the board clocks, separates the clock
#  groups and cuts the framework's quasi-static paths. What this file adds is
#  the SDRAM interface: the forwarded SDRAM clock and the I/O timing of the
#  chip.
#
#  The SDRAM part is guarded: if the PLL clock pin is not found (a different
#  Quartus version may name it differently) it is skipped with a warning in
#  the compile messages instead of failing the compile.
#============================================================================

derive_pll_clocks
derive_clock_uncertainty

# Set this to 0 to drop the SDRAM I/O constraints and fall back to the usual
# MiSTer arrangement, where the SDRAM pins are left to their I/O registers.
set constrain_sdram 1

#----------------------------------------------------------------------------
# SDRAM
#
# SDRAM_CLK is clk100 inverted, from a DDR output register, so the chip's clock
# edges are clk100's falling edges.
#
# Outputs leave I/O registers on the rising edge of clk100; the chip takes them
# half a clock (5 ns) later. TimeQuest's default relationship covers that.
#
# Inputs: with CAS latency 2 the chip sends a word after one of its edges, and
# sdram_line takes it on the second rising edge of clk100 after that, 15 ns
# later: a setup multicycle of 2, and none for hold: the next word leaves the
# chip 5 ns before that edge. -max is tAC, -min tOH. With late = 1 or 2 it is
# taken 10 or 20 ns after that: then set the multicycle to 3 or 4.
#
# Device numbers (AS4C32M16SB-7 / W9825G6KH-6, CAS latency 2):
#   tSU 1.5 ns   tH 0.8 ns   tAC 6.0 ns   tOH 2.5 ns
#----------------------------------------------------------------------------
# clk100 is the PLL's output with a 10 ns period, clk50 the one with 20 ns
set clk100 {}
set clk50 {}
foreach_in_collection c [get_clocks -nowarn {*|pll|pll_inst|altera_pll_i|*|divclk}] {
    if {abs([get_clock_info -period $c] - 10.0) < 0.01} { set clk100 [get_clock_info -name $c] }
    if {abs([get_clock_info -period $c] - 20.0) < 0.01} { set clk50 [get_clock_info -name $c] }
}

if {$constrain_sdram && $clk100 ne "" && [get_collection_size [get_ports -nowarn SDRAM_CLK]]} {

    create_generated_clock -name SDRAM_CLK -source [get_clock_info -targets [get_clocks $clk100]] \
                           -invert [get_ports SDRAM_CLK]

    set sdram_out [get_ports -nowarn {SDRAM_A[*] SDRAM_BA[*] SDRAM_DQ[*] SDRAM_nCS \
                                      SDRAM_nRAS SDRAM_nCAS SDRAM_nWE}]
    set sdram_dq  [get_ports -nowarn {SDRAM_DQ[*]}]

    set_output_delay -clock SDRAM_CLK -max  1.5 $sdram_out
    set_output_delay -clock SDRAM_CLK -min -0.8 $sdram_out

    set_input_delay  -clock SDRAM_CLK -max  6.0 $sdram_dq
    set_input_delay  -clock SDRAM_CLK -min  2.5 $sdram_dq
    set_multicycle_path -setup -end 2 -from [get_clocks SDRAM_CLK] -to [get_clocks $clk100]

    # always low
    set_false_path -to [get_ports -nowarn {SDRAM_CKE SDRAM_DQML SDRAM_DQMH}]

} else {
    post_message -type critical_warning "VAXstation4000.sdc: SDRAM I/O constraints skipped (no 100 MHz clock from the PLL)"
}

#----------------------------------------------------------------------------
# Two-clock paths between clk50 and clk100
#
# Crossings are timed at 10 ns unless listed here. Each one listed goes through
# an mcp_in or mcp_out in the source, which carries noise in simulation while
# the path may not have settled.
#----------------------------------------------------------------------------
if {$clk50 ne "" && $clk100 ne ""} {
    set c50 [get_clocks $clk50]
    set c100 [get_clocks $clk100]

    # The registers of a list of names, with a critical warning for each name
    # that finds none; the counts are there to see a name that finds too many.
    proc mcp_regs {what names} {
        set all {}
        foreach n $names {
            set c [get_registers -nowarn $n]
            set k [get_collection_size $c]
            if {$k == 0} {
                post_message -type critical_warning "VAXstation4000.sdc, $what: no register $n"
            } else {
                post_message "VAXstation4000.sdc, $what: $k registers $n"
                lappend all $n
            }
        }
        return $all
    }

    # From clk50, taken by registers that load only with ph (mcp_in).
    # vax_join: hin, iin and xin. l2_slow: hin, all of its registers.
    set names {{*l2_slow:old|*} {*l2_slow:dma|*}}
    foreach r {h_we h_rd h_d ic_flush tb_clr f_rst irq irl icr xd xi xf xp} { lappend names "*vax_join:j|$r*" }
    foreach n [mcp_regs "from clk50" $names] {
        set_multicycle_path -setup -end 2 -from $c50 -to [get_registers $n]
        set_multicycle_path -hold -end 1 -from $c50 -to [get_registers $n]
    }

    # A request's address, data, byte enables and direction, to l2_slow's copy. The
    # two clocks come from one PLL. The source holds them while its strobe is up,
    # until ack, and l2_slow takes them a clk50 or more after the strobe rose: they
    # do not change at that edge. The strobes are not listed: their hold is checked.
    # l2_slow checks this in simulation (took), "make held" in sim/cache at the
    # registers. The MMU's bwe is merged with bwdat[26].
    foreach {from to} {
        *mmu:mmu|pa[*]*             *l2_slow:old|q_adr[*]*
        *mmu:mmu|badr[*]*           *l2_slow:old|q_adr[*]*
        *mmu:mmu|bwdat[*]*          *l2_slow:old|q_dat[*]*
        *mmu:mmu|bwdat[26]*         *l2_slow:old|q_we*
        *vcache:vcache|ut_addr[*]*  *l2_slow:old|q_adr[*]*
        *vcache:vcache|ut_wdata[*]* *l2_slow:old|q_dat[*]*
        *vcache:vcache|ut_sel[*]*   *l2_slow:old|q_sel[*]*
        *vcache:vcache|ut_write*    *l2_slow:old|q_we*
        *ka49_dma:dma|d_adr[*]*     *l2_slow:dma|q_adr[*]*
        *ka49_dma:dma|d_dat[*]*     *l2_slow:dma|q_dat[*]*
        *ka49_dma:dma|d_sel[*]*     *l2_slow:dma|q_sel[*]*
        *ka49_dma:dma|d_we*         *l2_slow:dma|q_we*
    } {
        if {[llength [mcp_regs "held request" [list $from $to]]] == 2} {
            set_multicycle_path -hold -end 2 -from [get_registers $from] -to [get_registers $to]
        }
    }

    # The answer to a DMA request, from l2_slow: it is there before ack, stays until the
    # next request, and is loaded a clk50 after ack rose. ack is not listed. The boot
    # ROM's words: x_d loads only a clk100 after the edge that changed q and tog.
    # "make held" checks both.
    foreach {from to opt} {
        *l2_slow:dma|rdat[*]*       *ka49_dma:dma|m_rdat[*]*    -start
        *l2_slow:dma|err*           *ka49_dma:dma|m_err*        -start
        *ka49_xrom:xrom|q[*]*       *ka49_xrom:xrom|x_d[*]*     -end
    } {
        if {[llength [mcp_regs "held data" [list $from $to]]] == 2} {
            set_multicycle_path -hold $opt 1 -from [get_registers $from] -to [get_registers $to]
        }
    }

    # The memory's size changes only while the CPUs are in reset.
    foreach n [mcp_regs "memory size" {{*emu:emu|mem_opt*}}] {
        set_multicycle_path -setup -end 2 -from [get_registers $n] -to $c100
        set_multicycle_path -hold -end 1 -from [get_registers $n] -to $c100
    }

    # To clk50 (mcp_out): the microcoded CPU's answer. ack changes with clk50's edge;
    # err and rdat may come one clk100 earlier, and count only with ack.
    foreach n [mcp_regs "to clk50" {{*l2_slow:old|ack*} {*l2_slow:old|err*} {*l2_slow:old|rdat*}}] {
        set_multicycle_path -setup -start 2 -from [get_registers $n] -to $c50
        set_multicycle_path -hold -start 1 -from [get_registers $n] -to $c50
    }
} else {
    post_message -type critical_warning "VAXstation4000.sdc: clk50 or clk100 not found, two-clock paths timed at 10 ns"
}
