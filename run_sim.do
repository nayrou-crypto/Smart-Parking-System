# Lancer dans ModelSim :  do run_sim.do
vlib work
vcom -93 parking_pkg.vhd clk_divider.vhd btn_debounce.vhd place_manager.vhd
vcom -93 barrier_fsm.vhd parking_timer.vhd seg7_mux.vhd
vcom -93 smart_parking_top.vhd tb_smart_parking.vhd
vsim -t ps work.tb_smart_parking
add wave -divider {Entrees}
add wave -radix binary /tb_smart_parking/sw
add wave -radix binary /tb_smart_parking/btn
add wave -divider {Sorties}
add wave -radix binary /tb_smart_parking/led
add wave -radix binary /tb_smart_parking/an
add wave -radix binary /tb_smart_parking/seg
add wave -divider {Interne}
add wave /tb_smart_parking/uut/u_barrier/state
add wave -radix unsigned /tb_smart_parking/uut/free_count
add wave -radix unsigned /tb_smart_parking/uut/fee_sel
run -all
wave zoom full
