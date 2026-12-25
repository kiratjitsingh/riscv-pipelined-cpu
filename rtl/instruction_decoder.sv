module instruction_decoder (
    input wire [31:0] instruction,
    output wire [6:0] opcode,
    output wire [4:0] rd, rs1, rs2,
    output wire [2:0] funct3
);

assign opcode = instruction[6:0];
assign rd = instruction[11:7];
assign funct3 = instruction[14:12];
assign rs1 = instruction[19:15];
assign rs2 = instruction[24:20];

endmodule
