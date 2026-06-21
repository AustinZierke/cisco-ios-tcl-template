#!tcl
#==============================================================================
#  CISCO IOS TCL SCRIPT TEMPLATE  (Old School)
#==============================================================================
#  Script Name : cisco_ios_tcl_template.tcl
#  Creator     : falconfox
#  Platform    : Cisco IOS / IOS-XE (Tcl 8.3+)
#  Description : Starter template for legacy IOS Tcl automation.
#
#  DEPLOYMENT
#  ----------
#    1. Copy to router flash: copy tftp://server/cisco_ios_tcl_template.tcl flash:
#    2. Run interactively:    tclsh flash:cisco_ios_tcl_template.tcl
#    3. Or from config mode:  tclsh flash:cisco_ios_tcl_template.tcl
#
#  PREREQUISITES
#  -------------
#    - IOS Tcl support (feature tcl in some images)
#    - Reserve at least one VTY for Tcl exec/ios_config:
#        line vty 0 4
#         transport input none
#         login
#
#  NOTES
#  -----
#    - Use {exec {show ...}} to capture CLI output into a Tcl variable.
#    - Use ios_config to push configuration changes.
#    - Embedded Event Manager (EEM) policies use cli_open/cli_write instead.
#==============================================================================

#------------------------------------------------------------------------------
# GLOBAL CONFIGURATION — edit these values before running
#------------------------------------------------------------------------------

set ::SCRIPT_NAME    "cisco_ios_tcl_template.tcl"
set ::SCRIPT_VERSION "1.0"
set ::CREATOR        "falconfox"
set ::DEBUG          1          ;# 1 = verbose logging, 0 = quiet
set ::DRY_RUN        0          ;# 1 = simulate only, 0 = make changes

# Target resources for this template example
set ::TARGET_IFACE   "Loopback100"
set ::TARGET_IP      "10.255.255.100"
set ::TARGET_MASK    "255.255.255.255"
set ::TARGET_DESC    "Managed by Tcl script — falconfox"

# Log file on router flash (optional — comment out if not needed)
set ::LOG_FILE       "flash:tcl_template.log"

#------------------------------------------------------------------------------
# LOGGING HELPERS
#------------------------------------------------------------------------------

proc log_msg {level msg} {
    # Old-school timestamped console + optional flash log output.
    set ts [clock format [clock seconds] -format "%Y-%m-%d %H:%M:%S"]
    set line "\[$ts\] \[$level\] $msg"
    puts $line

    global LOG_FILE
    if {[info exists LOG_FILE] && $LOG_FILE ne ""} {
        catch {
            set fh [open $LOG_FILE a+]
            puts $fh $line
            close $fh
        }
    }
}

proc log_info  {msg} { log_msg "INFO"  $msg }
proc log_warn  {msg} { log_msg "WARN"  $msg }
proc log_error {msg} { log_msg "ERROR" $msg }
proc log_debug {msg} {
    global DEBUG
    if {$DEBUG} { log_msg "DEBUG" $msg }
}

#------------------------------------------------------------------------------
# BANNER — printed at script startup
#------------------------------------------------------------------------------

proc print_banner {} {
    global SCRIPT_NAME SCRIPT_VERSION CREATOR DRY_RUN
    puts ""
    puts "============================================================"
    puts "  CISCO IOS TCL SCRIPT"
    puts "  Name    : $SCRIPT_NAME"
    puts "  Version : $SCRIPT_VERSION"
    puts "  Creator : $CREATOR"
    if {$DRY_RUN} {
        puts "  Mode    : DRY-RUN (no config changes)"
    } else {
        puts "  Mode    : LIVE"
    }
    puts "============================================================"
    puts ""
}

#------------------------------------------------------------------------------
# CLI EXECUTION HELPERS
#------------------------------------------------------------------------------

proc ios_exec {cmd} {
    # Execute a show/exec command on a spare VTY and return output.
    # Requires a free VTY line (see PREREQUISITES above).
    log_debug "exec: $cmd"
    if {[catch {set result [exec $cmd]} err]} {
        log_error "exec failed: $cmd"
        log_error "reason : $err"
        return ""
    }
    return $result
}

proc ios_exec_lines {cmd} {
    # Return CLI output as a Tcl list of lines (strips CR/LF junk).
    set raw [ios_exec $cmd]
    if {$raw eq ""} { return [list] }
    return [split [string trim $raw] "\n"]
}

proc ios_configure {args} {
    # Push configuration lines via ios_config.
    # Usage: ios_configure "hostname ROUTER-A" "interface lo0" "no shut"
    global DRY_RUN
    log_debug "ios_config: $args"

    if {$DRY_RUN} {
        log_info "DRY-RUN — would configure: $args"
        return 1
    }

    if {[catch {set result [eval ios_config $args]} err]} {
        log_error "ios_config failed: $args"
        log_error "reason : $err"
        return 0
    }
    if {$result ne ""} {
        log_debug "ios_config output: $result"
    }
    return 1
}

#------------------------------------------------------------------------------
# PARSING HELPERS — classic line-by-line show command parsing
#------------------------------------------------------------------------------

proc parse_show_ip_int_brief {lines} {
    # Parse 'show ip interface brief' into a list of dict-like records.
    # Returns list of {interface ip status protocol}
    set results [list]
    foreach line $lines {
        set line [string trim $line]
        if {$line eq ""} { continue }
        if {[regexp {^Interface} $line]} { continue }

        # Typical format: FastEthernet0/0  10.1.1.1  YES manual up up
        if {[regexp {^(\S+)\s+(\S+)\s+\S+\s+\S+\s+(\S+)\s+(\S+)} $line -> if ip stat prot]} {
            lappend results [list $if $ip $stat $prot]
        }
    }
    return $results
}

proc interface_exists {ifname} {
    # Return 1 if interface appears in 'show ip interface brief'.
    set lines [ios_exec_lines "show ip interface brief"]
    foreach line $lines {
        if {[string match "$ifname *" $line] || [string match "$ifname" $line]} {
            return 1
        }
    }
    return 0
}

#------------------------------------------------------------------------------
# MAIN TASKS — replace these procs with your own logic
#------------------------------------------------------------------------------

proc task_precheck {} {
    # Validate environment before making changes.
    log_info "Running pre-checks..."

    set ver [ios_exec "show version | include IOS"]
    if {$ver eq ""} {
        log_warn "Could not determine IOS version"
    } else {
        log_info "Platform: [string trim $ver]"
    }

    set hostname [ios_exec "show running-config | include hostname"]
    log_info "Device: [string trim $hostname]"

    return 1
}

proc task_show_inventory {} {
    # Example: gather and display interface summary.
    log_info "Collecting interface table..."
    set lines [ios_exec_lines "show ip interface brief"]
    set parsed [parse_show_ip_int_brief $lines]

    puts ""
    puts "  INTERFACE SUMMARY"
    puts "  -----------------"
    foreach rec $parsed {
        set if   [lindex $rec 0]
        set ip   [lindex $rec 1]
        set stat [lindex $rec 2]
        set prot [lindex $rec 3]
        puts [format "  %-22s %-15s %4s/%4s" $if $ip $stat $prot]
    }
    puts ""
}

proc task_configure_loopback {} {
    # Example: idempotent loopback configuration.
    global TARGET_IFACE TARGET_IP TARGET_MASK TARGET_DESC

    log_info "Configuring $TARGET_IFACE..."

    if {[interface_exists $TARGET_IFACE]} {
        log_info "$TARGET_IFACE already exists — updating description/IP"
    } else {
        log_info "$TARGET_IFACE not found — creating"
    }

    set ok [ios_configure \
        "interface $TARGET_IFACE" \
        "description $TARGET_DESC" \
        "ip address $TARGET_IP $TARGET_MASK" \
        "no shutdown" \
    ]

    if {$ok} {
        log_info "$TARGET_IFACE configuration applied"
    } else {
        log_error "$TARGET_IFACE configuration failed"
    }
    return $ok
}

proc task_postcheck {} {
    # Verify changes took effect.
    global TARGET_IFACE
    log_info "Running post-check on $TARGET_IFACE..."
    set detail [ios_exec "show interface $TARGET_IFACE | include line protocol"]
    if {$detail ne ""} {
        log_info "Status: [string trim $detail]"
    }
    return 1
}

#------------------------------------------------------------------------------
# MAIN ENTRY POINT
#------------------------------------------------------------------------------

proc main {} {
    print_banner

    if {![task_precheck]} {
        log_error "Pre-check failed — aborting"
        return 1
    }

    task_show_inventory

    if {![task_configure_loopback]} {
        log_error "Configuration task failed"
        return 1
    }

    task_postcheck

    log_info "Script completed successfully"
    return 0
}

# Run main with top-level error trap (old-school catch wrapper)
if {[catch {set ::EXIT_CODE [main]} err]} {
    log_error "Unhandled exception: $err"
    set ::EXIT_CODE 1
}

#------------------------------------------------------------------------------
# EEM APPLET TEMPLATE (configure separately — not executed by tclsh)
#------------------------------------------------------------------------------
# Paste the following into global config mode to run this script on boot:
#
# event manager applet TCL_TEMPLATE_BOOT
#  event syslog pattern "SYS-5-RESTART"
#  action 1.0 cli command "enable"
#  action 2.0 cli command "tclsh flash:cisco_ios_tcl_template.tcl"
#  action 3.0 syslog msg "TCL_TEMPLATE_BOOT: script executed"
#
#------------------------------------------------------------------------------
# EEM TCL POLICY TEMPLATE (uses cli_open — different from tclsh exec/ios_config)
#------------------------------------------------------------------------------
# /*
# ::cisco::eem::event_register_debugger
#
# namespace import ::cisco::lib::*
#
# proc run_policy {} {
#     set fd [cli_open]
#     cli_write $fd "enable"
#     cli_write $fd "show ip interface brief"
#     set output [cli_read $fd]
#     cli_close $fd
#     action_syslog msg $output priority informational
# }
#
# if {[catch {run_policy} err]} {
#     action_syslog msg "EEM Tcl policy error: $err" priority errors
# }
# */
#==============================================================================

# Return exit code for interactive tclsh sessions
return $::EXIT_CODE