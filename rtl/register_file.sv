module register_file (
input wire [4:0] rs1, rs2, rd,
output wire [31:0] rdata1, rdata2,
input wire [31:0] wdata,
input wire reg_write,
input wire clk
);

//32 registers, each 32 bits wide
reg [31:0] memory [0:31];

//register x0 is always 0
assign rdata1 = (rs1==0) ? 0 : memory[rs1];
assign rdata2 = (rs2==0) ? 0 : memory[rs2];

always@(posedge clk) begin
    
    //make sure rd isn't 0

    if (reg_write && rd != 0) begin
        memory[rd] <= wdata;
    end
end

endmodule