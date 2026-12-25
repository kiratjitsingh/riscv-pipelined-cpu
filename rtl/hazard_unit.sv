module hazard_unit #(
    parameter ENABLE_FORWARDING = 1
)(
    // Decode stage
    input wire id_valid,
    input wire [4:0] id_rs1, id_rs2,
    input wire id_uses_rs1, id_uses_rs2,

    // Execute stage
    input wire ex_valid,
    input wire [4:0] ex_rs1, ex_rs2, ex_rd,
    input wire ex_uses_rs1, ex_uses_rs2,
    input wire ex_reg_write,
    input wire ex_mem_read,

    // Memory stage
    input wire mem_valid,
    input wire [4:0] mem_rd,
    input wire mem_reg_write,
    input wire mem_mem_read,

    // Writeback stage
    input wire wb_valid,
    input wire [4:0] wb_rd,
    input wire wb_reg_write,

    // Hazard controls
    output wire stall,
    output wire [1:0] forward_a,
    output wire [1:0] forward_b
);

    wire ex_dependency;
    wire mem_dependency;

    assign ex_dependency =
        id_valid && ex_valid && ex_reg_write &&
        (ex_rd != 0) &&
        ((id_uses_rs1 && id_rs1 == ex_rd) ||
         (id_uses_rs2 && id_rs2 == ex_rd));

    assign mem_dependency =
        id_valid && mem_valid && mem_reg_write &&
        (mem_rd != 0) &&
        ((id_uses_rs1 && id_rs1 == mem_rd) ||
         (id_uses_rs2 && id_rs2 == mem_rd));


//stall only for load-use hazards with forwarding enabled
    assign stall = ENABLE_FORWARDING ?
                   (ex_dependency && ex_mem_read) :
                   (ex_dependency || mem_dependency);

    wire mem_match_a, mem_match_b;
    wire wb_match_a, wb_match_b;

    assign mem_match_a =
        mem_valid && mem_reg_write &&
        mem_rd != 0 && mem_rd == ex_rs1;

    assign mem_match_b =
        mem_valid && mem_reg_write &&
        mem_rd != 0 && mem_rd == ex_rs2;

    assign wb_match_a =
        wb_valid && wb_reg_write &&
        wb_rd != 0 && wb_rd == ex_rs1;

    assign wb_match_b =
        wb_valid && wb_reg_write &&
        wb_rd != 0 && wb_rd == ex_rs2;


//MEM result takes priority over WB result

    assign forward_a =
        (!ENABLE_FORWARDING || !ex_valid || !ex_uses_rs1) ? 2'b00 :
        mem_match_a ? (mem_mem_read ? 2'b00 : 2'b10) :
        wb_match_a  ? 2'b01 : 2'b00;

    assign forward_b =
        (!ENABLE_FORWARDING || !ex_valid || !ex_uses_rs2) ? 2'b00 :
        mem_match_b ? (mem_mem_read ? 2'b00 : 2'b10) :
        wb_match_b  ? 2'b01 : 2'b00;

endmodule
