module sobel_axis_wrapper #(
    parameter WIDTH_SIZE  = 160,
    parameter HEIGHT_SIZE = 120,
    parameter PIXEL_WIDTH = 8
)(
    input  wire                   aclk,
    input  wire                   aresetn,

    // AXI4-Stream Slave (from AXI DMA MM2S)
    input  wire [PIXEL_WIDTH-1:0] s_axis_tdata,
    input  wire                   s_axis_tvalid,
    output wire                   s_axis_tready,
    input  wire                   s_axis_tlast,

    // AXI4-Stream Master (to AXI DMA S2MM)
    output reg  [PIXEL_WIDTH-1:0] m_axis_tdata,
    output reg                    m_axis_tvalid,
    input  wire                   m_axis_tready,
    output reg                    m_axis_tlast
);

    localparam integer TOTAL_PIXELS = WIDTH_SIZE * HEIGHT_SIZE;
    localparam integer LATENCY      = WIDTH_SIZE + 3;

    wire rst = ~aresetn;

    // Backpressure: pipeline and output registers advance only when downstream
    // is ready or no valid data is currently held on the output.
    wire pipe_en = m_axis_tready || !m_axis_tvalid;

    reg flushing;
    reg [15:0] in_cnt;
    reg [15:0] out_cnt;

    assign s_axis_tready = pipe_en && !flushing;

    wire in_handshake = s_axis_tvalid && s_axis_tready;
    wire core_step_en = flushing ? pipe_en : in_handshake;
    wire core_start   = !flushing && in_handshake && (in_cnt == 16'd0);

    wire                   core_ready;
    wire                   core_busy;
    wire                   core_done;
    wire                   core_valid_pixel;
    wire [PIXEL_WIDTH-1:0] core_pixel_out;

    accelerator #(
        .WIDTH_SIZE  (WIDTH_SIZE),
        .HEIGHT_SIZE (HEIGHT_SIZE),
        .PIXEL_WIDTH (PIXEL_WIDTH)
    ) u_accelerator (
        .clk         (aclk),
        .rst         (rst),
        .pipe_en     (core_step_en),
        .start       (core_start),
        .pixel_in    (s_axis_tdata),
        .ready       (core_ready),
        .busy        (core_busy),
        .done        (core_done),
        .valid_pixel (core_valid_pixel),
        .pixel_out   (core_pixel_out)
    );

    wire output_step = flushing ? pipe_en : (in_handshake && (in_cnt >= LATENCY));

    always @(posedge aclk or negedge aresetn) begin
        if (!aresetn) begin
            flushing      <= 1'b0;
            in_cnt        <= 16'd0;
            out_cnt       <= 16'd0;
            m_axis_tvalid <= 1'b0;
            m_axis_tdata  <= {PIXEL_WIDTH{1'b0}};
            m_axis_tlast  <= 1'b0;
        end else begin
            // Input counter and flush state
            if (!flushing) begin
                if (in_handshake) begin
                    if (s_axis_tlast || (in_cnt == TOTAL_PIXELS - 1)) begin
                        flushing <= 1'b1;
                        in_cnt   <= 16'd0;
                    end else begin
                        in_cnt <= in_cnt + 16'd1;
                    end
                end
            end else if (pipe_en) begin
                if (out_cnt == TOTAL_PIXELS - 1) begin
                    flushing <= 1'b0;
                end
            end

            // Registered AXI4-Stream Master output (no combinational loop)
            if (pipe_en) begin
                if (output_step) begin
                    m_axis_tvalid <= 1'b1;
                    m_axis_tdata  <= core_valid_pixel ? core_pixel_out : {PIXEL_WIDTH{1'b0}};
                    m_axis_tlast  <= (out_cnt == TOTAL_PIXELS - 1);
                    if (out_cnt == TOTAL_PIXELS - 1) begin
                        out_cnt <= 16'd0;
                    end else begin
                        out_cnt <= out_cnt + 16'd1;
                    end
                end else begin
                    m_axis_tvalid <= 1'b0;
                    m_axis_tlast  <= 1'b0;
                end
            end
        end
    end

endmodule
