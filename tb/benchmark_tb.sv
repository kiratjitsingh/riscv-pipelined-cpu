module benchmark_tb;

    reg clk = 0;
    reg reset = 1;

    always #5 clk = ~clk;

    wire halt_f, fault_f, halt_b, fault_b;

    wire [31:0] pc_f, cycles_f, retired_f;
    wire [31:0] stalls_f, redirects_f;

    wire [31:0] pc_b, cycles_b, retired_b;
    wire [31:0] stalls_b, redirects_b;

    integer index;
    integer i;

    pipeline_cpu #(.ENABLE_FORWARDING(1)) fast (
        .clk(clk),
        .reset(reset),
        .pc_out(pc_f),
        .halted(halt_f),
        .fault(fault_f),
        .cycles(cycles_f),
        .retired(retired_f),
        .stalls(stalls_f),
        .redirects(redirects_f)
    );

    pipeline_cpu #(.ENABLE_FORWARDING(0)) baseline (
        .clk(clk),
        .reset(reset),
        .pc_out(pc_b),
        .halted(halt_b),
        .fault(fault_b),
        .cycles(cycles_b),
        .retired(retired_b),
        .stalls(stalls_b),
        .redirects(redirects_b)
    );

    // Instruction encoders

    function [31:0] addi;
        input [4:0] rd, rs1;
        input [11:0] imm;
        begin
            addi = {imm, rs1, 3'b000, rd, 7'b0010011};
        end
    endfunction

    function [31:0] lw;
        input [4:0] rd, rs1;
        input [11:0] imm;
        begin
            lw = {imm, rs1, 3'b010, rd, 7'b0000011};
        end
    endfunction

    function [31:0] sw;
        input [4:0] rs2, rs1;
        input [11:0] imm;
        begin
            sw = {imm[11:5], rs2, rs1, 3'b010,
                  imm[4:0], 7'b0100011};
        end
    endfunction

    function [31:0] branch;
        input [4:0] rs1, rs2;
        input [2:0] fn;
        input [12:0] imm;
        begin
            branch = {imm[12], imm[10:5],
                      rs2, rs1, fn,
                      imm[4:1], imm[11], 7'b1100011};
        end
    endfunction

    // Initialize a new benchmark
    task begin_program;
        integer k;
        begin
            @(negedge clk);
            reset = 1;

            for (k = 0; k < 256; k = k + 1) begin
                fast.imem.memory[k] = 32'h00000013;
                baseline.imem.memory[k] = 32'h00000013;
            end

            index = 0;
        end
    endtask

    // Add instruction to both processors
    task emit;
        input [31:0] instr;
        begin
            fast.imem.memory[index] = instr;
            baseline.imem.memory[index] = instr;
            index = index + 1;
        end
    endtask

    // Execute both processors
    task run_program;
        input string name;
        input integer expected_retired;
        input integer expected_redirects;

        integer timeout_cycles;

        begin
            emit(32'h00100073);

            repeat (2) @(negedge clk);
            reset = 0;

            timeout_cycles = 0;

            while (!(halt_f && halt_b) &&
                   timeout_cycles < 2000) begin
                @(negedge clk);
                timeout_cycles = timeout_cycles + 1;
            end

            if (!halt_f || !halt_b || fault_f || fault_b)
                $fatal(1, "%s execution failed", name);

            if (retired_f !== expected_retired ||
                retired_b !== expected_retired)
                $fatal(1, "%s retirement mismatch", name);

            if (redirects_f !== expected_redirects ||
                redirects_b !== expected_redirects)
                $fatal(1, "%s redirect mismatch", name);

            // Machine-readable benchmark results
            $display("BENCH,%s,forwarding,%0d,%0d,%0d,%0d",
                      name, cycles_f, retired_f,
                      stalls_f, redirects_f);

            $display("BENCH,%s,baseline,%0d,%0d,%0d,%0d",
                      name, cycles_b, retired_b,
                      stalls_b, redirects_b);
        end
    endtask

    // Check architectural results against expected values
    task check_reg;
        input integer r;
        input [31:0] expected;
        begin
            if (fast.core.rf.memory[r] !== expected ||
                baseline.core.rf.memory[r] !== expected)
                $fatal(1, "x%0d mismatch: expected=%h F=%h B=%h",
                       r, expected,
                       fast.core.rf.memory[r],
                       baseline.core.rf.memory[r]);
        end
    endtask

    initial begin

        // Benchmark 1: Independent instructions

        begin_program();

        for (i = 0; i < 64; i = i + 1)
            emit(addi((i % 8) + 1, 0, i + 1));

        run_program("independent", 64, 0);

        for (i = 1; i <= 8; i = i + 1)
            check_reg(i, 56 + i);

        if (stalls_f != 0 || stalls_b != 0)
            $fatal(1, "Unexpected independent stalls");

        $display("PASS independent");

        // Benchmark 2: Dependent ALU chain

        begin_program();

        emit(addi(1, 0, 0));

        for (i = 0; i < 64; i = i + 1)
            emit(addi(1, 1, 1));

        run_program("alu_chain", 65, 0);

        check_reg(1, 64);

        if (stalls_f != 0)
            $fatal(1, "Unexpected ALU stalls");

        $display("PASS alu_chain");

        // Benchmark 3: Load-use dependencies

        begin_program();

        emit(addi(1, 0, 11));
        emit(sw(1, 0, 0));

        for (i = 0; i < 32; i = i + 1) begin
            emit(lw(2, 0, 0));
            emit(addi(3, 2, 1));
        end

        run_program("load_use", 66, 0);

        check_reg(2, 11);
        check_reg(3, 12);

        if (stalls_f != 32)
            $fatal(1, "Incorrect load-use stall count");

        $display("PASS load_use");

        // Benchmark 4: Branch loop

        begin_program();

        emit(addi(1, 0, 16));
        emit(addi(2, 0, 0));

        // Loop body
        emit(addi(2, 2, 1));
        emit(addi(1, 1, -1));
        emit(branch(1, 0, 3'b001, -8));

        // After the loop
        emit(sw(2, 0, 4));
        emit(lw(3, 0, 4));

        run_program("branch_loop", 52, 15);

        check_reg(1, 0);
        check_reg(2, 16);
        check_reg(3, 16);

        $display("PASS branch_loop");

        // Benchmark 5: Forwarding priority
        // and wrong path instruction flushing

        begin_program();

        emit(addi(1, 0, 5));
        emit(addi(1, 1, 2));
        emit(addi(2, 1, 1));
        emit(sw(2, 0, 0));

        emit(branch(0, 0, 3'b000, 12));

        // These instructions must be flushed
        emit(sw(0, 0, 0));
        emit(32'h00100073);

        emit(lw(3, 0, 0));
        emit(addi(4, 3, 1));

        run_program("forward_priority", 7, 1);

        check_reg(1, 7);
        check_reg(2, 8);
        check_reg(3, 8);
        check_reg(4, 9);

        $display("PASS forward_priority");

        $display("ALL CPU BENCHMARKS PASSED");
        $finish;
    end

endmodule
