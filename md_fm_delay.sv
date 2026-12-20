// The two phases are levels. Only the first c2 tick following a capture
// shifts the FIFO, even if the prescaler stretches either phase.
module md_fm_delay #(
    parameter integer DATA_WIDTH = 1,
    parameter integer SR_LENGTH  = 12
) (
    input  wire                  MCLK,
    input  wire                  c1,
    input  wire                  c2,
    input  wire [DATA_WIDTH-1:0] data_in,
    output wire [DATA_WIDTH-1:0] data_out
);
  localparam integer AW = $clog2(SR_LENGTH);
  reg     [        AW-1:0] head = 0;
  reg                      pending = 0;
  reg     [DATA_WIDTH-1:0] sample = 0;
  reg     [DATA_WIDTH-1:0] history     [0:SR_LENGTH-1]  /* synthesis syn_ramstyle="distributed" */;
  integer                  i;
  initial begin
    for (i = 0; i < SR_LENGTH; i = i + 1) history[i] = 0;
  end
  assign data_out = history[head];
  always @(posedge MCLK) begin
    if (c1) begin
      sample  <= data_in;
      pending <= 1;
    end else if (c2 && pending) begin
      history[head] <= sample;
      head          <= head == SR_LENGTH - 1 ? 0 : head + 1'b1;
      pending       <= 0;
    end
  end
endmodule

// Both banks rotate on the same phases. The original reset injects a zero
// at the write position, so resetting the pointer would change the results.
module md_fm_params (
    input  wire        clk,
    input  wire        c1,
    input  wire        c2,
    input  wire        rst,
    input  wire        bank,
    input  wire        obank,
    input  wire [ 7:0] data,
    input  wire [ 6:0] strobes,
    output wire [43:0] value
);
  // SSG, SL/RR, SR, AM/DR, KS/AR, TL, DT/MULTI
  wire [43:0] fields = {data[3:0], data, data[4:0], data[7], data[4:0], data[7:6], data[4:0], data[6:0], data[6:0]};
  wire [43:0] mask = {
    {4{strobes[6]}},
    {8{strobes[5]}},
    {5{strobes[4]}},
    {6{strobes[3]}},
    {7{strobes[2]}},
    {7{strobes[1]}},
    {7{strobes[0]}}
  };
  wire [87:0] prev;
  wire [87:0] update = bank ? {mask, 44'b0} : {44'b0, mask};
  wire [87:0] next_word = rst ? 88'b0 : (prev & ~update) | ({2{fields}} & update);
  md_fm_delay #(
      .DATA_WIDTH(88),
      .SR_LENGTH (12)
  ) delay (
      .MCLK    (clk),
      .c1      (c1),
      .c2      (c2),
      .data_in (next_word),
      .data_out(prev)
  );
  assign value = obank ? prev[87:44] : prev[43:0];
endmodule
// @formatter: verible
