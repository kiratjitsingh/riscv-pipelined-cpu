module control_unit (
    input  wire [31:0] instruction,

    output wire [4:0] rs1, rs2, rd,
    output wire [2:0] funct3,

    output reg [31:0] imm,
    output reg [2:0] alu_fn,
    output reg alu_alt,
    output reg [1:0] alu_src_a,
    output reg alu_src_imm,
    output reg reg_write,
    output reg mem_read,
    output reg mem_write,
    output reg [1:0] wb_sel,
    output reg branch,
    output reg jal,
    output reg jalr,
    output reg uses_rs1,
    output reg uses_rs2,
    output reg valid
);

wire [6:0] opcode;
wire [6:0] funct7 = instruction[31:25];

instruction_decoder decoder (
    .instruction(instruction),
    .opcode(opcode),
    .rd(rd),
    .rs1(rs1),
    .rs2(rs2),
    .funct3(funct3)
);

always @(*) begin
    // default control values
    imm = 0;
    alu_fn = 3'b000;
    alu_alt = 0;
    alu_src_a = 0;
    alu_src_imm = 0;
    reg_write = 0;
    mem_read = 0;
    mem_write = 0;
    wb_sel = 0;
    branch = 0;
    jal = 0;
    jalr = 0;
    uses_rs1 = 0;
    uses_rs2 = 0;
    valid = 0;

    case (opcode)

        // R-type
        7'b0110011: begin
        uses_rs1 = 1;
        uses_rs2 = 1;
        reg_write = 1;
        alu_fn = funct3;
        alu_alt = instruction[30];

        valid = (funct7 == 7'b0000000) ||
                ((funct7 == 7'b0100000) &&
                (funct3 == 3'b000 ||
                funct3 == 3'b101));
        end

        // I-type arithmetic
        7'b0010011: begin
        uses_rs1 = 1;
        reg_write = 1;
        alu_src_imm = 1;
        alu_fn = funct3;
        imm = {{20{instruction[31]}},
        instruction[31:20]};

        valid = 1;

            if (funct3 == 3'b001)
                valid = (funct7 == 0);

            if (funct3 == 3'b101) begin
                alu_alt = instruction[30];
                valid = (funct7 == 0 ||
                         funct7 == 7'b0100000);
            end
        end

        // Loads
        7'b0000011: begin
            uses_rs1 = 1;
            reg_write = 1;
            mem_read = 1;
            alu_src_imm = 1;
            wb_sel = 1;

            imm = {{20{instruction[31]}},
                   instruction[31:20]};

            valid = (funct3 == 0 || funct3 == 1 ||
                     funct3 == 2 || funct3 == 4 ||
                     funct3 == 5);
        end

        // Stores
        7'b0100011: begin
            uses_rs1 = 1;
            uses_rs2 = 1;
            mem_write = 1;
            alu_src_imm = 1;

            imm = {{20{instruction[31]}},
                   instruction[31:25],
                   instruction[11:7]};

            valid = (funct3 <= 2);
        end

        // Conditional branches
        7'b1100011: begin
            uses_rs1 = 1;
            uses_rs2 = 1;
            branch = 1;

            imm = {{19{instruction[31]}},
                   instruction[31],
                   instruction[7],
                   instruction[30:25],
                   instruction[11:8],
                   1'b0};

            valid = (funct3 != 2 && funct3 != 3);
        end

        // LUI
        7'b0110111: begin
            reg_write = 1;
            alu_src_a = 2; // Zero
            alu_src_imm = 1;
            imm = {instruction[31:12], 12'b0};
            valid = 1;
        end

        // AUIPC
        7'b0010111: begin
            reg_write = 1;
            alu_src_a = 1; // PC
            alu_src_imm = 1;
            imm = {instruction[31:12], 12'b0};
            valid = 1;
        end

        // JAL
        7'b1101111: begin
            jal = 1;
            reg_write = 1;
            wb_sel = 2; // PC + 4

            imm = {{11{instruction[31]}},
                   instruction[31],
                   instruction[19:12],
                   instruction[20],
                   instruction[30:21],
                   1'b0};

            valid = 1;
        end

        // JALR
        7'b1100111: begin
            uses_rs1 = 1;
            jalr = 1;
            reg_write = 1;
            wb_sel = 2;

            imm = {{20{instruction[31]}},
                   instruction[31:20]};

            valid = (funct3 == 0);
        end

        default: valid = 0;

    endcase

    // unsupported instructions cannot modify state
    if (!valid) begin
        reg_write = 0;
        mem_read = 0;
        mem_write = 0;
        branch = 0;
        jal = 0;
        jalr = 0;
        uses_rs1 = 0;
        uses_rs2 = 0;
    end
end

endmodule
