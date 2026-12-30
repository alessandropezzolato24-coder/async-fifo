`timescale 1ns/1ps

module tb_asynch_fifo;

    // ==================================================
    // Parameters
    // ==================================================

    localparam FIFO_WIDTH  = 8;
    localparam FIFO_DEPTH = 16;

    // ==================================================
    // DUT signals
    // ==================================================

// Write clock domain
logic wr_clk;
logic wr_rst_n;
logic wr_en;
logic [FIFO_WIDTH-1:0] wr_data;
logic full;

// Read clock domain
logic rd_clk;
logic rd_rst_n;
logic rd_en;
logic [FIFO_WIDTH-1:0] rd_data;
logic empty;

    logic [FIFO_WIDTH-1:0] expected_queue [$]; //Ideal FIFO -> Scoreboard

     // ==================================================
    // DUT instantiation
    // ==================================================

    async_fifo #(
        .DATA_WIDTH(FIFO_WIDTH),
        .DEPTH(FIFO_DEPTH)
    ) dut (
        .wr_clk(wr_clk),
        .wr_rst_n(wr_rst_n),
        .wr_en(wr_en),
        .wr_data(wr_data),
        .full(full),
        .rd_clk(rd_clk),
        .rd_rst_n(rd_rst_n),
        .rd_en(rd_en),
        .rd_data(rd_data),
        .empty(empty)
    );

    // ==================================================
    // Clock generation
    // ==================================================

parameter time WR_PERIOD = 10ns;
parameter time RD_PERIOD = 14ns;
parameter time RD_OFFSET = 1ns;

initial begin
    wr_clk = 0;
    forever #(WR_PERIOD/2) wr_clk = ~wr_clk;
end

initial begin
    rd_clk = 0;
    #(RD_OFFSET);
    forever #(RD_PERIOD/2) rd_clk = ~rd_clk;
end

//Write monitor

always @(posedge wr_clk) begin

    if (wr_rst_n && wr_en && !full) begin

        if (expected_queue.size() >= FIFO_DEPTH)
            $fatal(1, "FIFO overflow detected");

        expected_queue.push_back(wr_data);

    end
end

//Read monitor
logic [FIFO_WIDTH-1:0] expected_data;

always @(posedge rd_clk) begin
    if (rd_rst_n && rd_en && !empty) begin

        if (expected_queue.size() == 0)
            $fatal(1, "FIFO underflow detected");

        expected_data = expected_queue.pop_front();

        // Wait for the registered output to update
        #1ps;

        if (rd_data !== expected_data)
            $fatal(1, "Expected %h, received %h",
                   expected_data, rd_data);

    end
end

//Write task
task automatic write_data(
    input logic [FIFO_WIDTH-1:0] data
);

    @(negedge wr_clk);
    wr_data = data;
    wr_en   = 1'b1;

    @(negedge wr_clk);
    wr_en = 1'b0;

endtask

//Read task
task automatic read_data();

    @(negedge rd_clk);
    rd_en = 1'b1;

    @(negedge rd_clk);
    rd_en = 1'b0;

endtask

//Test sequence
initial begin

$display("[%0t] TEST 1: Reset", $time);

wr_rst_n = 0;
rd_rst_n = 0;

wr_en   = 0;
rd_en   = 0;
wr_data = '0;

expected_queue.delete();

repeat (5) @(negedge wr_clk);

fork
    begin
        @(negedge wr_clk);
        wr_rst_n = 1;
    end
    begin
        @(negedge rd_clk);
        rd_rst_n = 1;
    end
join

if (empty !== 1'b1 || full !== 1'b0)
    $fatal(1, "Incorrect flags after reset");

//Fill fifo
$display("[%0t] TEST 2: Fill FIFO", $time);

for (int i = 0; i < FIFO_DEPTH; i++) begin
    write_data($urandom);
end

if (full !== 1'b1)
    $fatal(1, "FIFO should be full");

if (expected_queue.size() != FIFO_DEPTH)
    $fatal(1, "Incorrect number of accepted writes");

//Overflow protection

$display("[%0t] TEST 3: Overflow protection", $time);

repeat (5)
    write_data($urandom);

if (expected_queue.size() != FIFO_DEPTH)
    $fatal(1, "Overflow protection failed");

//Drain FIFO
wait (!empty);

repeat (FIFO_DEPTH)
    read_data();

if (empty !== 1'b1)
    $fatal(1, "FIFO should be empty");

if (expected_queue.size() != 0)
    $fatal(1, "Scoreboard is not empty");

//Test underflow
repeat (5)
    read_data();

if (empty !== 1'b1)
    $fatal(1, "Underflow protection failed");

//read and write together
fork
    begin
        repeat (1000) begin
            @(negedge wr_clk);
            wr_en   = $urandom_range(0, 1);
            wr_data = $urandom;
        end

        @(negedge wr_clk);
        wr_en = 0;
    end

    begin
        repeat (1000) begin
            @(negedge rd_clk);
            rd_en = $urandom_range(0, 1);
        end

        @(negedge rd_clk);
        rd_en = 0;
    end
join

// Drain remaining data
while (expected_queue.size() != 0) begin
    read_data();
end

if (empty !== 1'b1)
    $fatal(1, "FIFO should be empty after final drain");

$display("All tests passed successfully");

$finish;

end

// Simulation watchdog
initial begin
    #1ms;
    $fatal(1, "Simulation timeout");
end

initial begin
    $dumpfile("async_fifo.vcd");
    $dumpvars(0, tb_asynch_fifo);
end

endmodule
