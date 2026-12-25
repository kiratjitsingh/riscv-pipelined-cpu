`timescale 1ns/1ps

module alu_tb;

reg [31:0] a, b;
reg [2:0] funct3;
reg alt;
wire [31:0] result;

integer passed = 0;

alu dut (
    .a(a),
    .b(b),
    .funct3(funct3),
    .alt(alt),
    .result(result)
);

task check(
    input [31:0] x, y,
    input [2:0] f,
    input alternate,
    input [31:0] expected
);
begin
    a = x;
    b = y;
    funct3 = f;
    alt = alternate;

    #1;

    if (result !== expected)
        $fatal(1, "Expected %h, got %h",
               expected, result);

    passed = passed + 1;
end
endtask

initial begin
    check(5, 10, 3'b000, 0, 15);
    check(10, 5, 3'b000, 1, 5);
    check(12, 10, 3'b111, 0, 8);
    check(12, 10, 3'b110, 0, 14);
    check(12, 10, 3'b100, 0, 6);
    check(1, 4, 3'b001, 0, 16);
    check(16, 2, 3'b101, 0, 4);

    check(32'hfffffff8, 1, 3'b101, 1,
          32'hfffffffc);

    check(32'hffffffff, 1, 3'b010, 0, 1);
    check(32'hffffffff, 1, 3'b011, 0, 0);

    // Edge cases
    check(32'hffffffff, 1, 3'b000, 0, 0);
    check(0, 1, 3'b000, 1, 32'hffffffff);
    check(1, 31, 3'b001, 0, 32'h80000000);
    check(1, 32, 3'b001, 0, 1);

    $display("PASS: All %0d ALU tests passed", passed);
    $finish;
end

endmodule
