module pipeline_cpu #(
    parameter ENABLE_FORWARDING = 1
)(
    input wire clk,
    input wire reset,

    output wire [31:0] pc_out,
    output wire halted,
    output wire fault,

    output wire [31:0] cycles,
    output wire [31:0] retired,
    output wire [31:0] stalls,
    output wire [31:0] redirects
);

    wire [31:0] instruction;
    wire [31:0] dmem_addr, dmem_wdata;
    wire [2:0] dmem_funct3;
    wire dmem_read, dmem_write;

    wire [31:0] mem_data;
    wire mem_fault;

    pipeline_core #(
        .ENABLE_FORWARDING(ENABLE_FORWARDING)
    ) core (
        .*
    );

    instruction_memory imem (
        .addr(pc_out),
        .instruction(instruction)
    );

    data_memory dmem (
        .clk(clk),
        .mem_read(dmem_read),
        .mem_write(dmem_write),
        .addr(dmem_addr),
        .wdata(dmem_wdata),
        .funct3(dmem_funct3),
        .rdata(mem_data),
        .fault(mem_fault)
    );

endmodule
