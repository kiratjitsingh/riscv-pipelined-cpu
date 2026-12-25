module data_memory_tb;

    reg clk = 0;
    reg mem_read = 0;
    reg mem_write = 0;
    reg [31:0] addr = 0;
    reg [31:0] wdata = 0;
    reg [2:0] funct3 = 0;

    wire [31:0] rdata;
    wire fault;

    integer passed = 0;

    always #5 clk = ~clk;

    data_memory dut (
        .clk(clk),
        .mem_read(mem_read),
        .mem_write(mem_write),
        .addr(addr),
        .wdata(wdata),
        .funct3(funct3),
        .rdata(rdata),
        .fault(fault)
    );

    task store;
        input [31:0] address;
        input [31:0] value;
        input [2:0] fn;
        begin
            @(negedge clk);
            addr = address;
            wdata = value;
            funct3 = fn;
            mem_read = 0;
            mem_write = 1;

            #1;
            if (fault !== 0)
                $fatal(1, "Unexpected store fault");

            @(negedge clk);
            mem_write = 0;
        end
    endtask

    task check_load;
        input [31:0] address;
        input [2:0] fn;
        input [31:0] expected;
        begin
            addr = address;
            funct3 = fn;
            mem_write = 0;
            mem_read = 1;

            #1;
            if (fault !== 0 || rdata !== expected)
                $fatal(1, "FAIL addr=%h expected=%h actual=%h",
                       address, expected, rdata);

            passed = passed + 1;
            $display("PASS addr=%h data=%h", address, rdata);
            mem_read = 0;
        end
    endtask

    task check_fault;
        input [31:0] address;
        input [2:0] fn;
        begin
            addr = address;
            funct3 = fn;
            mem_read = 1;
            mem_write = 0;

            #1;
            if (fault !== 1)
                $fatal(1, "Expected memory fault");

            passed = passed + 1;
            $display("PASS fault addr=%h", address);
            mem_read = 0;
        end
    endtask

    initial begin
        store(0, 32'h80FF1234, 3'b010);

        // Word and little-endian byte ordering
        check_load(0, 3'b010, 32'h80FF1234);
        check_load(0, 3'b100, 32'h00000034);
        check_load(1, 3'b100, 32'h00000012);

        // Signed and unsigned loads
        check_load(2, 3'b000, 32'hFFFFFFFF);
        check_load(2, 3'b100, 32'h000000FF);
        check_load(2, 3'b001, 32'hFFFF80FF);
        check_load(2, 3'b101, 32'h000080FF);

        // Partial stores preserve neighboring bytes
        store(1, 32'hAA, 3'b000);
        check_load(0, 3'b010, 32'h80FFAA34);

        store(2, 32'h5678, 3'b001);
        check_load(0, 3'b010, 32'h5678AA34);

        // Alignment and bounds
        check_fault(1, 3'b010);
        check_fault(3, 3'b001);
        check_fault(1024, 3'b000);

        // Last valid word
        store(1020, 32'hDEADBEEF, 3'b010);
        check_load(1020, 3'b010, 32'hDEADBEEF);

        $display("All %0d data memory checks passed.", passed);
        $finish;
    end

endmodule
