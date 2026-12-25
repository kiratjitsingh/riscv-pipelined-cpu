module single_cycle_cpu (
    input wire clk,
    input wire reset,

    output wire [31:0] pc_out,
    output reg halted,
    output reg fault,
    output reg [31:0] retired
);

    reg [31:0] pc_reg;
    reg [31:0] next_pc;

    wire [31:0] instruction;
    wire [4:0] rs1, rs2, rd;
    wire [2:0] funct3, alu_fn;
    wire [31:0] imm;

    wire alu_alt, alu_src_imm;
    wire [1:0] alu_src_a, wb_sel;

    wire reg_write, mem_read, mem_write;
    wire branch, jal, jalr;
    wire uses_rs1, uses_rs2, valid;

    wire [31:0] rdata1, rdata2;
    wire [31:0] alu_a, alu_b, alu_result;
    wire [31:0] mem_data, wb_data;
    wire mem_fault;

    reg branch_taken;

    wire fetch_fault;
    wire target_fault;
    wire ebreak;

    assign pc_out = pc_reg;

    assign fetch_fault = (pc_reg > 1020) ||
                         (pc_reg[1:0] != 0);

    assign ebreak = (instruction == 32'h00100073);

    instruction_memory imem (
        .addr(pc_reg),
        .instruction(instruction)
    );

    control_unit control (
        .instruction(instruction),
        .rs1(rs1),
        .rs2(rs2),
        .rd(rd),
        .funct3(funct3),
        .imm(imm),
        .alu_fn(alu_fn),
        .alu_alt(alu_alt),
        .alu_src_a(alu_src_a),
        .alu_src_imm(alu_src_imm),
        .reg_write(reg_write),
        .mem_read(mem_read),
        .mem_write(mem_write),
        .wb_sel(wb_sel),
        .branch(branch),
        .jal(jal),
        .jalr(jalr),
        .uses_rs1(uses_rs1),
        .uses_rs2(uses_rs2),
        .valid(valid)
    );

    register_file rf (
        .clk(clk),
        .rs1(rs1),
        .rs2(rs2),
        .rd(rd),
        .rdata1(rdata1),
        .rdata2(rdata2),
        .wdata(wb_data),
        .reg_write(reg_write && valid &&
                   !reset && !halted &&
                   !fetch_fault && !mem_fault &&
                   !target_fault)
    );

    // ALU operand selection
    assign alu_a = (alu_src_a == 1) ? pc_reg :
                   (alu_src_a == 2) ? 32'b0 : rdata1;

    assign alu_b = alu_src_imm ? imm : rdata2;

    alu execute (
        .a(alu_a),
        .b(alu_b),
        .funct3(alu_fn),
        .alt(alu_alt),
        .result(alu_result)
    );

    data_memory dmem (
        .clk(clk),
        .mem_read(mem_read && valid && !reset &&
                  !halted && !fetch_fault),
        .mem_write(mem_write && valid && !reset &&
                   !halted && !fetch_fault),
        .addr(alu_result),
        .wdata(rdata2),
        .funct3(funct3),
        .rdata(mem_data),
        .fault(mem_fault)
    );

    // Writeback selection
    assign wb_data = (wb_sel == 1) ? mem_data :
                     (wb_sel == 2) ? pc_reg + 4 :
                                     alu_result;

    // Branch comparison
    always @(*) begin
        branch_taken = 0;

        if (branch) begin
            case (funct3)
                3'b000: branch_taken = (rdata1 == rdata2);
                3'b001: branch_taken = (rdata1 != rdata2);
                3'b100: branch_taken =
                        ($signed(rdata1) < $signed(rdata2));
                3'b101: branch_taken =
                        ($signed(rdata1) >= $signed(rdata2));
                3'b110: branch_taken = (rdata1 < rdata2);
                3'b111: branch_taken = (rdata1 >= rdata2);
                default: branch_taken = 0;
            endcase
        end
    end

    // Next PC selection
    always @(*) begin
        next_pc = pc_reg + 4;

        if (jalr)
            next_pc = (rdata1 + imm) & 32'hFFFFFFFE;
        else if (jal || branch_taken)
            next_pc = pc_reg + imm;
    end

    assign target_fault = (next_pc[1:0] != 0);

    // Architectural state updates
    always @(posedge clk) begin
        if (reset) begin
            pc_reg <= 0;
            halted <= 0;
            fault <= 0;
            retired <= 0;
        end
        else if (!halted) begin
            if (fetch_fault) begin
                halted <= 1;
                fault <= 1;
            end
            else if (ebreak) begin
                halted <= 1;
            end
            else if (!valid || mem_fault || target_fault) begin
                halted <= 1;
                fault <= 1;
            end
            else begin
                pc_reg <= next_pc;
                retired <= retired + 1;
            end
        end
    end

endmodule
