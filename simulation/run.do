# From the repository root: vsim -c -do simulation/run.do
onerror {quit -force -code 1}
if {![file isdirectory work]} {vlib work}
vmap work work
foreach source [lsort [concat [glob rtl/*.v] [glob simulation/tb/*.v]]] {
    vlog -work work $source
}
foreach bench {tb_key_filter tb_key_scan tb_page_input tb_seg_display tb_led_ctrl tb_fp_cmd_tx tb_ack_parser tb_fp_ctrl tb_system tb_top} {
    echo "Running $bench"
    set report "simulation/$bench.log"
    transcript file $report
    transcript on
    vsim -onfinish stop work.$bench
    run -all
    quit -sim
    transcript off
    transcript file transcript
    set fd [open $report r]
    set result [read $fd]
    close $fd
    transcript on
    if {![regexp {ALL ([0-9]+ (SYSTEM |TOP LEVEL ))?TESTS PASSED} $result] || [regexp {\[FAIL\]|TEST FAILED|\*\* (Error|Fatal):} $result]} {
        echo "FAILED: see $report"
        quit -force -code 1
    }
}
echo "All 10 benches passed"
quit -force -code 0
