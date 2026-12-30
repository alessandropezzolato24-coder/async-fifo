module async_fifo #(
    parameter int DATA_WIDTH = 8,
    parameter int DEPTH = 16
)(
    // Write clock domain
    input  logic wr_clk,
    input  logic wr_rst_n,
    input  logic wr_en,
    input  logic [DATA_WIDTH-1:0] wr_data,
    output logic full,

    // Read clock domain
    input  logic rd_clk,
    input  logic rd_rst_n,
    input  logic rd_en,
    output logic [DATA_WIDTH-1:0] rd_data,
    output logic empty
);

localparam ADDR_WIDTH = $clog2(DEPTH);
//1 bit more in wr_ptr and rd_ptr than necessary because it will identify two cases
//When the ptr are the same because the FIFO is full or empty.
logic [ADDR_WIDTH:0] wr_bin, wr_bin_next;
logic [ADDR_WIDTH:0] rd_bin, rd_bin_next;

logic [ADDR_WIDTH:0] wr_gray_seq, wr_gray_comb_next;
logic [ADDR_WIDTH:0] rd_gray_seq, rd_gray_comb_next;

logic [DATA_WIDTH-1:0] fifo_mem [0:DEPTH-1];

(* ASYNC_REG = "TRUE" *) logic [ADDR_WIDTH:0] rd_gray_synch_0, rd_gray_synch;
(* ASYNC_REG = "TRUE" *) logic [ADDR_WIDTH:0] wr_gray_synch_0, wr_gray_synch;

logic write_ok, read_ok;

assign write_ok = wr_en && !full; //Allowed to write
assign read_ok = rd_en && !empty; //Allowed to read

//write pointer in Gray
assign wr_bin_next = wr_bin + write_ok;
assign wr_gray_comb_next = wr_bin_next ^ (wr_bin_next >> 1);

//read pointer in Gray
assign rd_bin_next = rd_bin + read_ok;
assign rd_gray_comb_next = rd_bin_next ^ (rd_bin_next >> 1);

// Write operation
always_ff @(posedge wr_clk or negedge wr_rst_n) begin
    if (!wr_rst_n) begin
        wr_bin <= '0;
    end else if (write_ok) begin
        fifo_mem[wr_bin[ADDR_WIDTH-1:0]] <= wr_data;
        wr_bin <= wr_bin_next; // Wrap naturally modulo 2*DEPTH, retaining the wrap bit.
    end
end

// Read operation
always_ff @(posedge rd_clk or negedge rd_rst_n) begin
    if (!rd_rst_n) begin
        rd_bin <='0;
        rd_data <= '0;
    end else if (read_ok) begin
        rd_data <= fifo_mem[rd_bin[ADDR_WIDTH-1:0]];
        rd_bin <= rd_bin_next; // Wrap naturally modulo 2*DEPTH, retaining the wrap bit.
    end
end

//Sample gray write
always_ff @(posedge wr_clk or negedge wr_rst_n) begin
    if (!wr_rst_n) begin
        wr_gray_seq <= '0;
    end else
        wr_gray_seq <= wr_gray_comb_next;
end

//Sample gray read
always_ff @(posedge rd_clk or negedge rd_rst_n) begin
    if (!rd_rst_n) begin
        rd_gray_seq <= '0;
    end else
        rd_gray_seq <= rd_gray_comb_next;
end

//Synch read pointer
always_ff @(posedge wr_clk or negedge wr_rst_n) begin
    if (!wr_rst_n) begin
        rd_gray_synch_0 <= '0;
        rd_gray_synch <= '0;
    end
    else begin
        rd_gray_synch_0 <= rd_gray_seq;
        rd_gray_synch <= rd_gray_synch_0;
    end
end

//Synch write pointer
always_ff @(posedge rd_clk or negedge rd_rst_n) begin
    if (!rd_rst_n) begin
        wr_gray_synch_0 <= '0;
        wr_gray_synch <= '0;
    end
    else begin
        wr_gray_synch_0 <= wr_gray_seq;
        wr_gray_synch <= wr_gray_synch_0;
    end
end

//Empty
always_ff @(posedge rd_clk or negedge rd_rst_n) begin
    if (!rd_rst_n) begin
        empty <= 1'b1;
    end
    else begin
        empty <= ( rd_gray_comb_next == wr_gray_synch );
    end
end

// Full flag
always_ff @(posedge wr_clk or negedge wr_rst_n) begin
    if (!wr_rst_n) begin
        full <= 1'b0;
    end else begin
        full <= (
            wr_gray_comb_next ==
            {~rd_gray_synch[ADDR_WIDTH:ADDR_WIDTH-1],
               rd_gray_synch[ADDR_WIDTH-2:0]}
        );
    end
end

endmodule
