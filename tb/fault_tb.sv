module fault_tb;

    parameter ENABLE_FORWARDING = 1;

    reg clk = 0;
    reg reset = 1;

    wire [31:0] pc_out, cycles, retired, stalls, redirects;
    wire halted, fault;

    integer i;

    always #5 clk = ~clk;

    pipeline_cpu #(.ENABLE_FORWARDING(ENABLE_FORWARDING)) dut (.*);

    task prepare;
    begin
        @(negedge clk);
        reset = 1;

        for (i = 0; i < 256; i = i + 1)
            dut.imem.memory[i] = 32'h00000013;

        dut.dmem.memory[0] = 8'h12;
        dut.dmem.memory[1] = 0;
        dut.dmem.memory[2] = 0;
        dut.dmem.memory[3] = 0;
    end
    endtask

    task run;
    begin
        repeat (2) @(negedge clk);
        reset = 0;

        for (i = 0; i < 100 && !halted; i = i + 1)
            @(negedge clk);

        if (halted !== 1)
            $fatal(1, "CPU did not halt");
    end
    endtask

    initial begin

        // Older store completes, younger store is suppressed
        prepare();
        dut.imem.memory[0] = 32'h00700093;
        dut.imem.memory[1] = 32'h00900113;
        dut.imem.memory[2] = 32'h00102023;
        dut.imem.memory[3] = 32'hffffffff;
        dut.imem.memory[4] = 32'h00202023;

        run();

        if (fault !== 1 || retired !== 3 ||
            dut.dmem.memory[0] !== 8'd7)
            $fatal(1, "Illegal instruction test failed");

        $display("PASS illegal instruction");

        // Misaligned load must not write its destination
        prepare();
        dut.imem.memory[0] = 32'h00900113;
        dut.imem.memory[1] = 32'h00102103;

        run();

        if (fault !== 1 || retired !== 1 ||
            dut.core.rf.memory[2] !== 32'd9)
            $fatal(1, "Misaligned load test failed");

        $display("PASS misaligned load");

        // Misaligned store must not modify memory
        prepare();
        dut.imem.memory[0] = 32'h00700093;
        dut.imem.memory[1] = 32'h001020a3;

        run();

        if (fault !== 1 || retired !== 1 ||
            dut.dmem.memory[0] !== 8'h12 ||
            dut.dmem.memory[1] !== 8'h00)
            $fatal(1, "Misaligned store test failed");

        $display("PASS misaligned store");

        // Misaligned JALR must not write link register
        prepare();
        dut.imem.memory[0] = 32'h00900293;
        dut.imem.memory[1] = 32'h002002e7;

        run();

        if (fault !== 1 || retired !== 1 ||
            dut.core.rf.memory[5] !== 32'd9)
            $fatal(1, "Misaligned jump test failed");

        $display("PASS misaligned jump");

        // Taken branch skips illegal instruction and EBREAK
        prepare();
        dut.imem.memory[0] = 32'h00000663;
        dut.imem.memory[1] = 32'hffffffff;
        dut.imem.memory[2] = 32'h00100073;
        dut.imem.memory[3] = 32'h00500093;
        dut.imem.memory[4] = 32'h00100073;

        run();

        if (fault !== 0 || retired !== 2 ||
            dut.core.rf.memory[1] !== 32'd5)
            $fatal(1, "Wrong path test failed");

        $display("PASS wrong path flush");

        $display("All fault tests passed");
        $finish;
    end

endmodule
