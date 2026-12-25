module pipeline_core #(
    parameter ENABLE_FORWARDING = 1
)(
    input wire clk,
    input wire reset,
    input wire [31:0] instruction,
    output wire [31:0] dmem_addr,
    output wire [31:0] dmem_wdata,
    output wire [2:0] dmem_funct3,
    output wire dmem_read,
    output wire dmem_write,
    input wire [31:0] mem_data,
    input wire mem_fault,
    output wire [31:0] pc_out,
    output reg halted,
    output reg fault,
    output reg [31:0] cycles,
    output reg [31:0] retired,
    output reg [31:0] stalls,
    output reg [31:0] redirects
);

    //Instruction fetch

    reg [31:0] pc;
    reg front_stopped;
    wire fetch_fault;
    assign pc_out = pc;
    assign fetch_fault =
        (pc > 1020) || (pc[1:0] != 0);


    // IF/ID pipeline register
    reg id_valid;
    reg id_fetch_fault;
    reg [31:0] id_pc, id_instruction;

    // Instruction decode

    wire [4:0] id_rs1, id_rs2, id_rd;
    wire [2:0] id_funct3, id_alu_fn;
    wire [31:0] id_imm;
    wire id_alu_alt, id_alu_src_imm;
    wire [1:0] id_alu_src_a, id_wb_sel;
    wire id_reg_write, id_mem_read, id_mem_write;
    wire id_branch, id_jal, id_jalr;
    wire id_uses_rs1, id_uses_rs2, id_legal;
    wire [31:0] rf_a, rf_b;
    wire [31:0] id_value_a, id_value_b;
    wire id_ebreak;

    assign id_ebreak =
        (id_instruction == 32'h00100073);

    control_unit control (
        .instruction(id_instruction),
        .rs1(id_rs1),
        .rs2(id_rs2),
        .rd(id_rd),
        .funct3(id_funct3),
        .imm(id_imm),
        .alu_fn(id_alu_fn),
        .alu_alt(id_alu_alt),
        .alu_src_a(id_alu_src_a),
        .alu_src_imm(id_alu_src_imm),
        .reg_write(id_reg_write),
        .mem_read(id_mem_read),
        .mem_write(id_mem_write),
        .wb_sel(id_wb_sel),
        .branch(id_branch),
        .jal(id_jal),
        .jalr(id_jalr),
        .uses_rs1(id_uses_rs1),
        .uses_rs2(id_uses_rs2),
        .valid(id_legal)
    );

    // MEM/WB pipeline register
    reg wb_valid, wb_reg_write;
    reg wb_stop, wb_stop_fault;

    reg [4:0] wb_rd;
    reg [31:0] wb_data;
    wire wb_write;

    assign wb_write =
        wb_valid && wb_reg_write &&
        !wb_stop && !reset && !halted;

    register_file rf (
        .clk(clk),
        .rs1(id_rs1),
        .rs2(id_rs2),
        .rd(wb_rd),
        .rdata1(rf_a),
        .rdata2(rf_b),
        .wdata(wb_data),
        .reg_write(wb_write)
    );

    // Writeback to decode bypass
    assign id_value_a =
        (wb_write && wb_rd != 0 && wb_rd == id_rs1)
        ? wb_data : rf_a;

    assign id_value_b =
        (wb_write && wb_rd != 0 && wb_rd == id_rs2)
        ? wb_data : rf_b;

    // ID/EX pipeline register
    reg ex_valid;
    reg ex_stop, ex_stop_fault;
    reg [31:0] ex_pc, ex_imm;
    reg [31:0] ex_value_a, ex_value_b;
    reg [4:0] ex_rs1, ex_rs2, ex_rd;
    reg [2:0] ex_funct3, ex_alu_fn;
    reg ex_uses_rs1, ex_uses_rs2;
    reg ex_alu_alt, ex_alu_src_imm;
    reg [1:0] ex_alu_src_a, ex_wb_sel;
    reg ex_reg_write, ex_mem_read, ex_mem_write;
    reg ex_branch, ex_jal, ex_jalr;

    // Execute stage   

    // EX/MEM pipeline register
    reg mem_valid;
    reg mem_stop, mem_stop_fault;
    reg [4:0] mem_rd;
    reg [2:0] mem_funct3;
    reg mem_reg_write;
    reg mem_mem_read, mem_mem_write;
    reg [1:0] mem_wb_sel;
    reg [31:0] mem_result;
    reg [31:0] mem_store_data;
    reg [31:0] mem_pc_plus4;

    wire stall;
    wire [1:0] forward_a, forward_b;

    hazard_unit #(
        .ENABLE_FORWARDING(ENABLE_FORWARDING)
    ) hazards (
        .id_valid(id_valid && id_legal &&
                  !id_fetch_fault),
        .id_rs1(id_rs1),
        .id_rs2(id_rs2),
        .id_uses_rs1(id_uses_rs1),
        .id_uses_rs2(id_uses_rs2),

        .ex_valid(ex_valid),
        .ex_rs1(ex_rs1),
        .ex_rs2(ex_rs2),
        .ex_rd(ex_rd),
        .ex_uses_rs1(ex_uses_rs1),
        .ex_uses_rs2(ex_uses_rs2),
        .ex_reg_write(ex_reg_write),
        .ex_mem_read(ex_mem_read),

        .mem_valid(mem_valid),
        .mem_rd(mem_rd),
        .mem_reg_write(mem_reg_write),
        .mem_mem_read(mem_mem_read),

        .wb_valid(wb_valid),
        .wb_rd(wb_rd),
        .wb_reg_write(wb_write),

        .stall(stall),
        .forward_a(forward_a),
        .forward_b(forward_b)
    );

    wire [31:0] mem_forward_value;
    wire [31:0] ex_source_a, ex_source_b;
    wire [31:0] alu_a, alu_b, alu_result;

    assign mem_forward_value =
        (mem_wb_sel == 2) ? mem_pc_plus4 : mem_result;

    assign ex_source_a =
        (forward_a == 2) ? mem_forward_value :
        (forward_a == 1) ? wb_data : ex_value_a;

    assign ex_source_b =
        (forward_b == 2) ? mem_forward_value :
        (forward_b == 1) ? wb_data : ex_value_b;

    assign alu_a =
        (ex_alu_src_a == 1) ? ex_pc :
        (ex_alu_src_a == 2) ? 32'b0 : ex_source_a;

    assign alu_b =
        ex_alu_src_imm ? ex_imm : ex_source_b;

    alu execute (
        .a(alu_a),
        .b(alu_b),
        .funct3(ex_alu_fn),
        .alt(ex_alu_alt),
        .result(alu_result)
    );

    // Branch comparison
    reg branch_taken;

    always @(*) begin
        branch_taken = 0;

        if (ex_branch) begin
            case (ex_funct3)
                3'b000: branch_taken =
                    (ex_source_a == ex_source_b);

                3'b001: branch_taken =
                    (ex_source_a != ex_source_b);

                3'b100: branch_taken =
                    ($signed(ex_source_a) <
                     $signed(ex_source_b));

                3'b101: branch_taken =
                    ($signed(ex_source_a) >=
                     $signed(ex_source_b));

                3'b110: branch_taken =
                    (ex_source_a < ex_source_b);

                3'b111: branch_taken =
                    (ex_source_a >= ex_source_b);

                default: branch_taken = 0;
            endcase
        end
    end

    wire redirect;
    wire [31:0] branch_target;
    wire target_fault;

    assign redirect =
        ex_valid && !ex_stop &&
        (branch_taken || ex_jal || ex_jalr);

    assign branch_target =
        ex_jalr ? ((ex_source_a + ex_imm) &
                   32'hFFFFFFFE) :
                  (ex_pc + ex_imm);

    assign target_fault =
        redirect && (branch_target[1:0] != 0);

    // Data memory

    assign dmem_addr = mem_result;
    assign dmem_wdata = mem_store_data;
    assign dmem_funct3 = mem_funct3;

    assign dmem_read =
        mem_valid && mem_mem_read &&
        !mem_stop && !reset && !halted;

    assign dmem_write =
        mem_valid && mem_mem_write &&
        !mem_stop && !reset && !halted;


    // Pipeline registers and control

    always @(posedge clk) begin
        if (reset) begin
            pc <= 0;
            halted <= 0;
            fault <= 0;
            front_stopped <= 0;
            id_valid <= 0;
            ex_valid <= 0;
            mem_valid <= 0;
            wb_valid <= 0;
            cycles <= 0;
            retired <= 0;
            stalls <= 0;
            redirects <= 0;
        end

        else if (!halted) begin

            cycles <= cycles + 1;

            // WB: Retire completed instructions
            if (wb_valid) begin
                if (wb_stop) begin
                    halted <= 1;
                    fault <= wb_stop_fault;
                end
                else begin
                    retired <= retired + 1;
                end
            end

            // MEM -> WB
            wb_valid <= mem_valid;
            wb_rd <= mem_rd;
            wb_reg_write <= mem_reg_write;
            wb_stop <= mem_stop || mem_fault;
            wb_stop_fault <= mem_stop_fault || mem_fault;

            case (mem_wb_sel)
                2'b01: wb_data <= mem_data;
                2'b10: wb_data <= mem_pc_plus4;
                default: wb_data <= mem_result;
            endcase

            // EX -> MEM
            mem_valid <= ex_valid;
            mem_rd <= ex_rd;
            mem_funct3 <= ex_funct3;

            mem_reg_write <= ex_reg_write;
            mem_mem_read <= ex_mem_read;
            mem_mem_write <= ex_mem_write;

            mem_wb_sel <= ex_wb_sel;

            mem_result <= alu_result;
            mem_store_data <= ex_source_b;
            mem_pc_plus4 <= ex_pc + 4;

            mem_stop <= ex_stop || target_fault;
            mem_stop_fault <= ex_stop_fault || target_fault;

            // Oldest fault has priority
            if (mem_valid && mem_fault) begin
                mem_valid <= 0;
                ex_valid <= 0;
                id_valid <= 0;
                front_stopped <= 1;
            end

            // Stop fetching: older instructions drain
            else if (ex_valid &&
                     (ex_stop || target_fault)) begin
                ex_valid <= 0;
                id_valid <= 0;
                front_stopped <= 1;
            end

            // Branch or jump: flush younger instructions
            else if (redirect) begin
                pc <= branch_target;
                id_valid <= 0;
                ex_valid <= 0;

                redirects <= redirects + 1;
            end

            // Hold PC and IF/ID: insert bubble into EX
            else if (stall) begin
                ex_valid <= 0;
                stalls <= stalls + 1;
            end

            // Continue draining after a stop
            else if (front_stopped) begin
                id_valid <= 0;
                ex_valid <= 0;
            end

            else begin

                // ID -> EX
                ex_valid <= id_valid;
                ex_pc <= id_pc;
                ex_imm <= id_imm;

                ex_value_a <= id_value_a;
                ex_value_b <= id_value_b;

                ex_rs1 <= id_rs1;
                ex_rs2 <= id_rs2;
                ex_rd <= id_rd;

                ex_uses_rs1 <= id_uses_rs1;
                ex_uses_rs2 <= id_uses_rs2;

                ex_funct3 <= id_funct3;
                ex_alu_fn <= id_alu_fn;
                ex_alu_alt <= id_alu_alt;

                ex_alu_src_a <= id_alu_src_a;
                ex_alu_src_imm <= id_alu_src_imm;
                ex_wb_sel <= id_wb_sel;

                ex_reg_write <= id_legal && id_reg_write;
                ex_mem_read <= id_legal && id_mem_read;
                ex_mem_write <= id_legal && id_mem_write;

                ex_branch <= id_branch;
                ex_jal <= id_jal;
                ex_jalr <= id_jalr;

                ex_stop <= id_fetch_fault ||
                           id_ebreak || !id_legal;

                ex_stop_fault <= id_fetch_fault ||
                                (!id_legal && !id_ebreak);

                // IF -> ID
                id_valid <= 1;
                id_pc <= pc;
                id_fetch_fault <= fetch_fault;

                id_instruction <= fetch_fault ?
                    32'h00000013 : instruction;

                pc <= pc + 4;
            end
        end
    end

endmodule
