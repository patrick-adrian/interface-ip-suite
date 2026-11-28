//==============================================================================
//  File:         ip_coverage.svh
//  Description:  Portable functional coverage.
//
//  Native covergroups are parsed but ignored by Verilator 5.042 (COVERIGN),
//  so the repository uses this small library on every simulator. Bins are named
//  strings declared up front; a coverpoint's coverage is the fraction of
//  declared bins hit at least once. Samples that match no declared bin are
//  counted separately and reported, never silently dropped.
//
//  Each test writes its bin hit counts to CSV; scripts/merge_coverage.py
//  merges the CSVs of a regression into one report.
//==============================================================================

class ip_coverpoint;

    string                 name;
    protected string       bins_q[$];
    protected int unsigned hits[string];
    protected int unsigned unexpected[string];
    int unsigned           num_samples;

    function new(string name);
        this.name = name;
    endfunction

    function void add_bin(string bin_name);
        if (!hits.exists(bin_name)) begin
            bins_q.push_back(bin_name);
            hits[bin_name] = 0;
        end
    endfunction

    function void add_bins(string bin_names[$]);
        foreach (bin_names[i]) add_bin(bin_names[i]);
    endfunction

    function void sample(string bin_name);
        num_samples++;
        if (hits.exists(bin_name)) hits[bin_name]++;
        else if (unexpected.exists(bin_name)) unexpected[bin_name]++;
        else unexpected[bin_name] = 1;
    endfunction

    function int unsigned num_bins();
        return bins_q.size();
    endfunction

    function int unsigned num_hit();
        int unsigned n = 0;
        foreach (bins_q[i]) if (hits[bins_q[i]] > 0) n++;
        return n;
    endfunction

    function real percent();
        if (bins_q.size() == 0) return 0.0;
        return 100.0 * real'(num_hit()) / real'(bins_q.size());
    endfunction

    function int unsigned get_hits(string bin_name);
        return hits.exists(bin_name) ? hits[bin_name] : 0;
    endfunction

    function void report(bit show_bins);
        $display("  %-34s %6.2f%%  (%0d/%0d bins, %0d samples)",
                 name, percent(), num_hit(), num_bins(), num_samples);
        foreach (bins_q[i]) begin
            if (show_bins || hits[bins_q[i]] == 0)
                $display("      %-40s %0d%s", bins_q[i], hits[bins_q[i]],
                         hits[bins_q[i]] == 0 ? "   <-- HOLE" : "");
        end
        foreach (unexpected[b])
            $display("      %-40s %0d   (undeclared bin)", b, unexpected[b]);
    endfunction

    function void write_csv(int fd, string group_name);
        foreach (bins_q[i])
            $fdisplay(fd, "%s,%s,%s,%0d", group_name, name, bins_q[i], hits[bins_q[i]]);
    endfunction

endclass


class ip_covergroup;

    // Every group registers itself so environments can report and export all
    // coverage without tracking individual groups.
    static ip_covergroup all[$];

    string        name;
    ip_coverpoint points[$];

    function new(string name);
        this.name = name;
        all.push_back(this);
    endfunction

    function ip_coverpoint add_point(string point_name, string bin_names[$] = {});
        ip_coverpoint cp = new(point_name);
        cp.add_bins(bin_names);
        points.push_back(cp);
        return cp;
    endfunction

    // Declares every combination of a_bins and b_bins. Sample it with
    // cross_key(bin_a, bin_b).
    function ip_coverpoint add_cross(string point_name, string a_bins[$], string b_bins[$]);
        ip_coverpoint cp = new(point_name);
        foreach (a_bins[i])
            foreach (b_bins[j])
                cp.add_bin(cross_key(a_bins[i], b_bins[j]));
        points.push_back(cp);
        return cp;
    endfunction

    static function string cross_key(string a, string b);
        return {a, " x ", b};
    endfunction

    // Average of the coverpoint percentages, matching the default weighting
    // of native covergroups.
    function real percent();
        real sum = 0.0;
        if (points.size() == 0) return 0.0;
        foreach (points[i]) sum += points[i].percent();
        return sum / real'(points.size());
    endfunction

    function void report(bit show_bins = 0);
        $display("Functional coverage: %s  %0.2f%%", name, percent());
        foreach (points[i]) points[i].report(show_bins);
    endfunction

    function void write_csv(int fd);
        foreach (points[i]) points[i].write_csv(fd, name);
    endfunction

    static function void report_all(bit show_bins = 0);
        foreach (all[i]) all[i].report(show_bins);
    endfunction

    // Writes "group,point,bin,hits" rows for every group to the file named
    // by the +COV_FILE plusarg, if given.
    static function void write_all_csv();
        string path;
        int    fd;
        if (!$value$plusargs("COV_FILE=%s", path)) return;
        fd = $fopen(path, "w");
        if (fd == 0) begin
            ip_report::warning("COV", $sformatf("cannot open coverage file %s", path));
            return;
        end
        $fdisplay(fd, "group,point,bin,hits");
        foreach (all[i]) all[i].write_csv(fd);
        $fclose(fd);
    endfunction

endclass
