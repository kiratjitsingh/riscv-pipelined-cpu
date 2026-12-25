module hazard_unit_tb;

    reg id_valid = 1;
    reg [4:0] id_rs1 = 0, id_rs2 = 0;
    reg id_uses_rs1 = 1, id_uses_rs2 = 1;

    reg ex_valid = 1;
    reg [4:0] ex_rs1 = 0, ex_rs2 = 0, ex_rd = 0;
    reg ex_uses_rs1 = 1, ex_uses_rs2 = 1;
    reg ex_reg_write = 0, ex_mem_read = 0;

    reg mem_valid = 1;
    reg [4:0] mem_rd = 0;
    reg mem_reg_write = 0, mem_mem_read = 0;

    reg wb_valid = 1;
    reg [4:0] wb_rd = 0;
    reg wb_reg_write = 0;

    wire stall, stall_only;
    wire [1:0] forward_a, forward_b;
    wire [1:0] unused_a, unused_b;

    integer passed = 0;

    hazard_unit dut (
        .*
    );

    hazard_unit #(.ENABLE_FORWARDING(0)) baseline (
        .stall(stall_only),
        .forward_a(unused_a),
        .forward_b(unused_b),
        .*
    );

    task check;
        input expected_stall;
        input expected_baseline;
        input [1:0] expected_a;
        input [1:0] expected_b;
        begin
            #1;

            if (stall !== expected_stall ||
                stall_only !== expected_baseline ||
                forward_a !== expected_a ||
                forward_b !== expected_b)
                $fatal(1,
                    "FAIL test %0d stall=%b baseline=%b A=%b B=%b",
                    passed + 1, stall, stall_only,
                    forward_a, forward_b);

            passed = passed + 1;
            $display("PASS hazard test %0d", passed);
        end
    endtask

    initial begin

        // 1. No dependencies
        check(0, 0, 0, 0);

        // 2. ALU dependency: only baseline stalls
        id_rs1 = 5;
        ex_rd = 5;
        ex_reg_write = 1;
        check(0, 1, 0, 0);

        // 3. Load-use dependency: both stall
        ex_mem_read = 1;
        check(1, 1, 0, 0);

        // 4. Unused source register: no false hazard
        id_uses_rs1 = 0;
        check(0, 0, 0, 0);

        // 5. Invalid execute stage
        id_uses_rs1 = 1;
        ex_valid = 0;
        check(0, 0, 0, 0);

        // 6. Register x0 cannot create a dependency
        ex_valid = 1;
        ex_rd = 0;
        id_rs1 = 0;
        check(0, 0, 0, 0);

        ex_reg_write = 0;
        ex_mem_read = 0;

        // 7. EX/MEM forwarding to operand A
        ex_rs1 = 7;
        mem_rd = 7;
        mem_reg_write = 1;
        check(0, 0, 2, 0);

        // 8. MEM/WB forwarding to operand B
        ex_rs2 = 8;
        wb_rd = 8;
        wb_reg_write = 1;
        check(0, 0, 2, 1);

        // 9. Newer result wins over older result
        wb_rd = 7;
        check(0, 0, 2, 0);

        // 10. Forward from MEM/WB when MEM is invalid
        mem_valid = 0;
        check(0, 0, 1, 0);

        // 11. Baseline stalls on memory-stage dependency
        mem_valid = 1;
        id_rs1 = 7;
        check(0, 1, 2, 0);

        // 12. MEM-stage load cannot forward its address
        mem_mem_read = 1;
        check(0, 1, 0, 0);

        $display("All %0d hazard tests passed.", passed);
        $finish;
    end

endmodule
