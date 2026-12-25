`timescale 1ns/1ps

module instruction_decoder_tb;

reg [31:0] instruction;
wire [6:0] opcode;
wire [4:0] rd, rs1, rs2;
wire [2:0] funct3;

instruction_decoder dut (.*);

initial begin
    // ADDI x1, x0, 5
    instruction = 32'h00500093;
    #1;
    if (opcode !== 7'b0010011 || rd !== 1 ||
        rs1 !== 0 || funct3 !== 0)
        $fatal(1, "ADDI decode failed");

    // ADD x3, x1, x2
    instruction = 32'h002081B3;
    #1;
    if (opcode !== 7'b0110011 || rd !== 3 ||
        rs1 !== 1 || rs2 !== 2 || funct3 !== 0)
        $fatal(1, "ADD decode failed");

    // SUB x3, x1, x2
    instruction = 32'h402081B3;
    #1;
    if (opcode !== 7'b0110011 || rd !== 3 ||
        rs1 !== 1 || rs2 !== 2 || funct3 !== 0)
        $fatal(1, "SUB decode failed");

    $display("All decoder tests passed");
    $finish;
end

endmodule
