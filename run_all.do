# ModelSim : do run_all.do   (apres cd vers le dossier du fichier)
vlib work
vcom -93 smart_parking_all.vhd
vsim -t ps work.tb_smart_parking
add wave -radix binary /tb_smart_parking/sw
add wave -radix binary /tb_smart_parking/btn
add wave -radix binary /tb_smart_parking/led
add wave -radix binary /tb_smart_parking/an
add wave -radix binary /tb_smart_parking/seg
add wave /tb_smart_parking/uut/u_barrier/state
add wave -radix unsigned /tb_smart_parking/uut/free_count
add wave -radix unsigned /tb_smart_parking/uut/fee_sel
run -all
wave zoom full
