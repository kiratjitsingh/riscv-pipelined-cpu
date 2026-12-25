module pipeline_cpu_tb;
    parameter ENABLE_FORWARDING = 1;

    wire [31:0] cycles, stalls, redirects;

    reg clk = 0;
    reg reset = 1;

    wire [31:0] pc_out, retired;
    wire halted, fault;

    integer i;
    integer passed = 0;

    always #5 clk = ~clk;

    pipeline_cpu #(
        .ENABLE_FORWARDING(ENABLE_FORWARDING)
    ) dut (
        .cycles(cycles),
        .stalls(stalls),
        .redirects(redirects),
        .clk(clk),
        .reset(reset),
        .pc_out(pc_out),
        .halted(halted),
        .fault(fault),
        .retired(retired)
    );

    task check_reg;
        input integer r;
        input [31:0] expected;
        begin
            if (dut.core.rf.memory[r] !== expected)
                $fatal(1, "FAIL x%0d expected=%h actual=%h",
                       r, expected, dut.core.rf.memory[r]);

            passed = passed + 1;
            $display("PASS x%0d = %h", r, expected);
        end
    endtask

    initial begin
        #1;

        // Initialize instruction memory with NOPs
        for (i = 0; i < 256; i = i + 1)
            dut.imem.memory[i] = 32'h00000013;

        dut.imem.memory[0]  = 32'h00500093; // addi x1,x0,5
        dut.imem.memory[1]  = 32'h00A00113; // addi x2,x0,10
        dut.imem.memory[2]  = 32'h002081B3; // add x3,x1,x2
        dut.imem.memory[3]  = 32'h00302023; // sw x3,0(x0)
        dut.imem.memory[4]  = 32'h00002203; // lw x4,0(x0)
        dut.imem.memory[5]  = 32'h00320463; // beq x4,x3,+8
        dut.imem.memory[6]  = 32'h06300293; // skipped
        dut.imem.memory[7]  = 32'h00100293; // addi x5,x0,1
        dut.imem.memory[8]  = 32'h00321463; // bne x4,x3,+8
        dut.imem.memory[9]  = 32'h00228293; // addi x5,x5,2
        dut.imem.memory[10] = 32'h0080036F; // jal x6,+8
        dut.imem.memory[11] = 32'h06300293; // skipped
        dut.imem.memory[12] = 32'h03C00393; // addi x7,x0,60
        dut.imem.memory[13] = 32'h00038467; // jalr x8,0(x7)
        dut.imem.memory[14] = 32'h06300293; // skipped
        dut.imem.memory[15] = 32'h00000497; // auipc x9,0
        dut.imem.memory[16] = 32'h12345537; // lui x10,0x12345
        dut.imem.memory[17] = 32'h00100013; // addi x0,x0,1
        dut.imem.memory[18] = 32'h00000593; // addi x11,x0,0
        dut.imem.memory[19] = 32'h00100073; // ebreak

        repeat (2) @(negedge clk);
        reset = 0;

        for (i = 0; i < 200 && !halted; i = i + 1)
            @(negedge clk);

        if (!halted || fault)
            $fatal(1, "CPU failed: PC=%h fault=%b",
                   pc_out, fault);

        check_reg(1, 5);
        check_reg(2, 10);
        check_reg(3, 15);
        check_reg(4, 15);
        check_reg(5, 3);
        check_reg(6, 44);
        check_reg(7, 60);
        check_reg(8, 56);
        check_reg(9, 60);
        check_reg(10, 32'h12345000);
        check_reg(11, 0);

        if (retired !== 16)
            $fatal(1, "Incorrect retirement count: %0d", retired);

        $display("Instructions retired: %0d", retired);
        $display("All %0d register checks passed.", passed);
        
        if (redirects !== 3)
            $fatal(1, "Incorrect redirect count");

        if (ENABLE_FORWARDING && stalls !== 1)
            $fatal(1, "Incorrect load-use stall count");

        $display("Forwarding enabled: %0d",
                 ENABLE_FORWARDING);
        $display("Total cycles: %0d", cycles);
        $display("Data hazard stalls: %0d", stalls);
        $display("Control redirects: %0d", redirects);
        $display("CPI: %0.4f", $itor(cycles) / retired);
        $display("IPC: %0.4f", $itor(retired) / cycles);

        $display("PIPELINED CPU PASS");
    

        $finish;
    end

endmodule
