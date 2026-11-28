//==============================================================================
//  File:         ip_report.svh
//  Description:  Static logging and pass/fail accounting. Every environment
//                reports through this class so all logs share one format and
//                the regression script can rely on a single pass/fail banner:
//                  "TEST PASSED" / "TEST FAILED"
//
//  Verbosity (+VERBOSITY=<n>): 0 = errors and summary only, 1 = default,
//                              2 = per-transaction debug.
//==============================================================================

typedef enum int {
    IP_NONE  = 0,
    IP_LOW   = 1,
    IP_DEBUG = 2
} ip_verbosity_e;

class ip_report;

    static int unsigned   num_errors   = 0;
    static int unsigned   num_warnings = 0;
    static int unsigned   num_checks   = 0;
    static int unsigned   max_errors   = 20;    // Error messages beyond this are counted, not printed.
    static ip_verbosity_e verbosity    = IP_LOW;

    static function void configure();
        int v;
        $timeformat(-9, 1, " ns", 0);
        if ($value$plusargs("VERBOSITY=%d", v)) verbosity = ip_verbosity_e'(v);
        if ($value$plusargs("MAX_ERRORS=%d", v)) max_errors = v;
    endfunction

    static function void info(string tag, string msg, ip_verbosity_e level = IP_LOW);
        if (verbosity >= level) $display("[%t] INFO  [%s] %s", $time, tag, msg);
    endfunction

    static function void warning(string tag, string msg);
        num_warnings++;
        $display("[%t] WARN  [%s] %s", $time, tag, msg);
    endfunction

    static function void error(string tag, string msg);
        num_errors++;
        if (num_errors <= max_errors)
            $display("[%t] ERROR [%s] %s", $time, tag, msg);
        else if (num_errors == max_errors + 1)
            $display("[%t] ERROR [%s] further error messages suppressed", $time, tag);
    endfunction

    // Records one scoreboard-style check; returns the result for chaining.
    static function bit check(bit ok, string tag, string msg);
        num_checks++;
        if (!ok) error(tag, msg);
        return ok;
    endfunction

    static function void fatal(string tag, string msg);
        num_errors++;
        $display("[%t] FATAL [%s] %s", $time, tag, msg);
        $display("TEST FAILED");
        $fatal(1, "%s", msg);
    endfunction

    // Seed reported by the simulation. The simulator RNG itself is seeded by
    // the run scripts (+verilator+seed+<n> / xsim -sv_seed <n>); +SEED is the
    // same value, passed so tests can log and reproduce it.
    static function int unsigned get_seed();
        int unsigned seed;
        if (!$value$plusargs("SEED=%d", seed)) seed = 1;
        return seed;
    endfunction

    // Prints the final summary. A test with zero checks is a failure: it
    // verified nothing.
    static function bit final_report(string test_name);
        bit passed;
        passed = (num_errors == 0) && (num_checks > 0);
        $display("");
        $display("==================== %s ====================", test_name);
        $display("  checks   : %0d", num_checks);
        $display("  errors   : %0d", num_errors);
        $display("  warnings : %0d", num_warnings);
        $display("  seed     : %0d", get_seed());
        if (num_checks == 0) $display("  no checks were performed");
        if (passed) $display("TEST PASSED");
        else        $display("TEST FAILED");
        return passed;
    endfunction

endclass
