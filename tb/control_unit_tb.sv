`timescale 1ns/1ps

module control_unit_tb;

reg [31:0] instruction;

wire [31:0] imm;
wire reg_write, mem_read, mem_write;
wire branch, jal, jalr, valid, alu_alt;
wire [1:0] wb_sel;

control_unit dut (
    .instruction(instruction),
    .imm(imm),
    .reg_write(reg_write),
    .mem_read(mem_read),
    .mem_write(mem_write),
    .branch(branch),
    .jal(jal),
    .jalr(jalr),
    .valid(valid),
    .alu_alt(alu_alt),
    .wb_sel(wb_sel)
);

initial begin

    // ADDI x1, x0, -1
    instruction = 32'hfff00093;
    #1;
    if (!valid || !reg_write ||
        imm !== 32'hffffffff || alu_alt)
        $fatal(1, "ADDI failed");

    // SUB x3, x1, x2
    instruction = 32'h402081b3;
    #1;
    if (!valid || !reg_write || !alu_alt)
        $fatal(1, "SUB failed");

    // LW x5, -8(x4)
    instruction = 32'hff822283;
    #1;
    if (!valid || !mem_read ||
        imm !== 32'hfffffff8 || wb_sel != 1)
        $fatal(1, "LW failed");

    // SW x3, 12(x4)
    instruction = 32'h00322623;
    #1;
    if (!valid || !mem_write ||
        reg_write || imm !== 32'd12)
        $fatal(1, "SW failed");

    // JAL x1, 8
    instruction = 32'h008000ef;
    #1;
    if (!valid || !jal ||
        imm !== 32'd8 || wb_sel != 2)
        $fatal(1, "JAL failed");

    // BEQ x0, x0, 8
    instruction = 32'h00000463;
    #1;
    if (!valid || !branch || imm !== 32'd8)
        $fatal(1, "BEQ failed");

    // Unsupported ECALL
    instruction = 32'h00000073;
    #1;
    if (valid || reg_write || mem_write)
        $fatal(1, "Invalid instruction failed");

    $display("PASS: All 7 control tests passed");
    $finish;

end

endmodule
