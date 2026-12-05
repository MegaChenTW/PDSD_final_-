#!/bin/bash
set -e
cd "$(dirname "$0")"
nc=/usr/cad/cadence/INCISIV/INCISIVE_15.20.039/tools/bin/64bit/ncverilog
dc=/usr/cad/synopsys/synthesis/cur/amd64/syn/bin/dc_shell
case "$1" in
  rtl) "$nc" +access+r +incdir+. +nclibdirname+rtl_work -l v4_5_rtl.log tb_window_generator128x128.v ;;
  param) "$nc" +incdir+. +nclibdirname+param_work -l v4_5_param.log tb_window_generator_parameters.v ;;
  synth) "$dc" -f synth_v4_5.tcl > v4_5_synthesis.log 2>&1 ;;
  gls) "$nc" +access+r +define+GLS +ncnowarn+CUVWSP +sdf_verbose +incdir+. +nclibdirname+gls_work -l v4_5_gls.log tb_window_generator128x128.v ;;
  dummy-rtl) "$nc" +access+r +incdir+. +nclibdirname+dummy_rtl_work -l v4_5_dummy_rtl.log tb_dummy_data_independence.v ;;
  dummy-gls) "$nc" +access+r +define+GLS +ncnowarn+CUVWSP +sdf_verbose +incdir+. +nclibdirname+dummy_gls_work -l v4_5_dummy_gls.log tb_dummy_data_independence.v ;;
  *) exit 2 ;;
esac
