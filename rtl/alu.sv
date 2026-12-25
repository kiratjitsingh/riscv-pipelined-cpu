module alu (
input  wire [31:0] a, b,
input  wire [2:0] funct3,
input  wire alt,
output reg  [31:0] result
);

always @(*) begin
    case (funct3)
    3'b000: result = alt ? a - b : a + b; //add, sub
    3'b001: result = a << b[4:0];  //left shift
    3'b010: result = {31'b0, ($signed(a) < $signed(b))};
    //^signed comparison
    3'b011: result = {31'b0, (a < b)}; //unsigned comparison
    3'b100: result = a ^ b;

    //arithmetic or logical right shift
    3'b101: begin
            if (alt)
                result = $signed(a) >>> b[4:0];
            else
                result = a >> b[4:0];
        end
        3'b110: result = a | b;
        3'b111: result = a & b;
        default: result = 32'b0;
    endcase
end

endmodule
