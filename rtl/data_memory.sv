module data_memory (
    input wire clk,
    input wire mem_read,
    input wire mem_write,
    input wire [31:0] addr,
    input wire [31:0] wdata,
    input wire [2:0] funct3,
    output reg [31:0] rdata,
    output reg fault
);

//1 KB byte-addressable memory
    reg [7:0] memory [0:1023];

    always @(*) begin
        rdata = 0;
        fault = 0;

        if (mem_read || mem_write) begin
            if (mem_read && mem_write)
                fault = 1;
            else begin
                case (funct3)
                    3'b000, 3'b100:
                        fault = (addr > 1023);

                    3'b001, 3'b101:
                        fault = (addr > 1022 ||
                                 addr[0] != 0);

                    3'b010:
                        fault = (addr > 1020 ||
                                 addr[1:0] != 0);

                    default:
                        fault = 1;
                endcase

                if (mem_write && funct3 > 3'b010)
                    fault = 1;
            end
        end

        if (mem_read && !fault) begin
            case (funct3)
                3'b000:
                    rdata = {{24{memory[addr][7]}},
                             memory[addr]};

                3'b001:
                    rdata = {{16{memory[addr+1][7]}},
                             memory[addr+1], memory[addr]};

                3'b010:
                    rdata = {memory[addr+3],
                             memory[addr+2],
                             memory[addr+1],
                             memory[addr]};

                3'b100:
                    rdata = {24'b0, memory[addr]};

                3'b101:
                    rdata = {16'b0, memory[addr+1],
                             memory[addr]};
            endcase
        end
    end

    always @(posedge clk) begin
        if (mem_write && !fault) begin
            case (funct3)
                3'b000:
                    memory[addr] <= wdata[7:0];

                3'b001: begin
                    memory[addr]   <= wdata[7:0];
                    memory[addr+1] <= wdata[15:8];
                end

                3'b010: begin
                    memory[addr]   <= wdata[7:0];
                    memory[addr+1] <= wdata[15:8];
                    memory[addr+2] <= wdata[23:16];
                    memory[addr+3] <= wdata[31:24];
                end
            endcase
        end
    end

endmodule
