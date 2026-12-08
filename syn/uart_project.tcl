#-------------------------------------------------------------------------------
# Файл   : uart_project.tcl
# Проєкт : Лабораторна робота №III, варіант 25 (UART, VHDL-2008)
# Автор  : Турак Микола Ігорович, КІ-409
#
# Опис:
#   Створює (перестворює) проєкт Quartus Prime Lite для uart_top
#   під Intel Cyclone IV E EP4CE10F17C8.
#
# Запуск (з кореня репозиторію):
#   quartus_sh -t syn/uart_project.tcl
#   quartus_sh --flow compile syn/uart_top
#   quartus_sta syn/uart_top
#-------------------------------------------------------------------------------

package require ::quartus::project

set script_dir   [file dirname [file normalize [info script]]]
set project_name "uart_top"

cd $script_dir

# Перестворюємо проєкт з нуля, щоб налаштування завжди відповідали скрипту.
if {[project_exists $project_name]} {
    project_open $project_name -revision $project_name
    project_close
}
project_new $project_name -revision $project_name -overwrite

# Мікросхема
set_global_assignment -name FAMILY "Cyclone IV E"
set_global_assignment -name DEVICE EP4CE10F17C8
set_global_assignment -name TOP_LEVEL_ENTITY uart_top

# Мова та вихідні файли (шляхи відносно каталогу syn/)
set_global_assignment -name VHDL_INPUT_VERSION VHDL_2008
set_global_assignment -name VHDL_FILE ../src/uart_tx.vhd
set_global_assignment -name VHDL_FILE ../src/uart_rx.vhd
set_global_assignment -name VHDL_FILE ../src/uart_top.vhd

# Часові обмеження
set_global_assignment -name SDC_FILE uart_top.sdc

# Звіти та результати
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files
set_global_assignment -name NUM_PARALLEL_PROCESSORS ALL

# Параметри UART (дублюють значення за замовчуванням з uart_top.vhd)
set_parameter -name CLK_FREQ  50000000
set_parameter -name BAUD_RATE 115200

project_close

puts "Project $project_name created in $script_dir"
