#!/bin/bash
set -e
cd "$(dirname "$0")"
nc=/usr/cad/cadence/INCISIV/INCISIVE_15.20.039/tools/bin/64bit/ncverilog
dc=/usr/cad/synopsys/synthesis/cur/amd64/syn/bin/dc_shell
case "$1" in
  rtl) "$nc" +access+r +incdir+. +nclibdirname+rtl_work -l v4_3_rtl.log tb_window_generator128x128.v ;;
  param) "$nc" +incdir+. +nclibdirname+param_work -l v4_3_param.log tb_window_generator_parameters.v ;;
  synth) "$dc" -f synth_v4_3.tcl > v4_3_synthesis.log 2>&1 ;;
  gls) "$nc" +access+r +define+GLS +ncnowarn+CUVWSP +sdf_verbose +incdir+. +nclibdirname+gls_work -l v4_3_gls.log tb_window_generator128x128.v ;;
  *) exit 2 ;;
esac
