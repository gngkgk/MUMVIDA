module sram_single_bank #(
    parameter ADDR_WIDTH = 10,
    parameter DATA_WIDTH = 128,
    parameter DEPTH = 1024
)(
    input  clk,
    input  rst_n,
    input  [ADDR_WIDTH-1:0] rd_addr,
    input  [ADDR_WIDTH-1:0] wr_addr,
    input  [DATA_WIDTH-1:0] wr_data,
    input  wr_en,
    output [DATA_WIDTH-1:0] rd_data
);
    
    reg [DATA_WIDTH-1:0] memory [0:DEPTH-1];
    
    // Write logic
    always @(posedge clk) begin
        if (wr_en)
            memory[wr_addr] <= wr_data;
    end
    
    // Read logic (combinational)
    assign rd_data = memory[rd_addr];
    
endmodule