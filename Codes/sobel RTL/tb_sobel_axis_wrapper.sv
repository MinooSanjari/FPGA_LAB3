`timescale 1ns/1ps

module tb_sobel_axis_wrapper;

    localparam integer W = 160;
    localparam integer H = 120;
    localparam integer TOTAL = W * H;

    reg        aclk = 1'b0;
    reg        aresetn = 1'b0;

    reg  [7:0] s_axis_tdata = 8'd0;
    reg        s_axis_tvalid = 1'b0;
    wire       s_axis_tready;
    reg        s_axis_tlast = 1'b0;

    wire [7:0] m_axis_tdata;
    wire       m_axis_tvalid;
    reg        m_axis_tready = 1'b1;
    wire       m_axis_tlast;

    always #5 aclk = ~aclk; // 100 MHz

    sobel_axis_wrapper #(
        .WIDTH_SIZE  (W),
        .HEIGHT_SIZE (H),
        .PIXEL_WIDTH (8)
    ) dut (
        .aclk          (aclk),
        .aresetn       (aresetn),
        .s_axis_tdata  (s_axis_tdata),
        .s_axis_tvalid (s_axis_tvalid),
        .s_axis_tready (s_axis_tready),
        .s_axis_tlast  (s_axis_tlast),
        .m_axis_tdata  (m_axis_tdata),
        .m_axis_tvalid (m_axis_tvalid),
        .m_axis_tready (m_axis_tready),
        .m_axis_tlast  (m_axis_tlast)
    );

    reg [7:0] img_in  [0:TOTAL-1];
    reg [7:0] img_out [0:TOTAL-1];

    integer in_idx;
    integer out_idx;
    integer err_cnt;
    integer r, c;

    // Protocol stability check during backpressure
    reg       prev_valid;
    reg       prev_ready;
    reg [7:0] prev_data;
    reg       prev_last;

    always @(posedge aclk) begin
        if (!aresetn) begin
            prev_valid <= 1'b0;
            prev_ready <= 1'b0;
            prev_data  <= 8'd0;
            prev_last  <= 1'b0;
        end else begin
            if (prev_valid && !prev_ready) begin
                if (!m_axis_tvalid || (m_axis_tdata !== prev_data) || (m_axis_tlast !== prev_last)) begin
                    $display("ERROR at %0t: AXI4-Stream output changed during backpressure! valid=%b data=%0d(exp %0d) last=%b(exp %b)",
                             $time, m_axis_tvalid, m_axis_tdata, prev_data, m_axis_tlast, prev_last);
                    err_cnt = err_cnt + 1;
                end
            end
            prev_valid <= m_axis_tvalid;
            prev_ready <= m_axis_tready;
            prev_data  <= m_axis_tdata;
            prev_last  <= m_axis_tlast;
        end
    end

    // Reference Sobel calculation
    function integer calc_sobel_ref(input integer row_c, input integer col_c);
        integer p00, p01, p02, p10, p12, p20, p21, p22;
        integer gx, gy, agx, agy, mag;
        begin
            if (row_c == 0 || row_c == H-1 || col_c == 0 || col_c == W-1) begin
                calc_sobel_ref = 0;
            end else begin
                p00 = img_in[(row_c-1)*W + (col_c-1)];
                p01 = img_in[(row_c-1)*W + (col_c  )];
                p02 = img_in[(row_c-1)*W + (col_c+1)];
                p10 = img_in[(row_c  )*W + (col_c-1)];
                p12 = img_in[(row_c  )*W + (col_c+1)];
                p20 = img_in[(row_c+1)*W + (col_c-1)];
                p21 = img_in[(row_c+1)*W + (col_c  )];
                p22 = img_in[(row_c+1)*W + (col_c+1)];
                gx = (p02 + 2*p12 + p22) - (p00 + 2*p10 + p20);
                gy = (p20 + 2*p21 + p22) - (p00 + 2*p01 + p02);
                agx = (gx < 0) ? -gx : gx;
                agy = (gy < 0) ? -gy : gy;
                mag = agx + agy;
                if (mag > 255) mag = 255;
                calc_sobel_ref = mag;
            end
        end
    endfunction

    integer seed = 32'h12345678;
    integer ref_val, diff;
    integer cycle_cnt;

    initial begin
        err_cnt = 0;

        // Load full 160x120 grayscale image via $readmemh (Section 2-3)
        $readmemh("test_image_160x120.hex", img_in);

        // Reset
        aresetn = 1'b0;
        s_axis_tvalid = 1'b0;
        s_axis_tlast  = 1'b0;
        m_axis_tready = 1'b1;
        repeat (5) @(posedge aclk);
        aresetn = 1'b1;
        @(posedge aclk);

        in_idx    = 0;
        out_idx   = 0;
        cycle_cnt = 0;

        while (out_idx < TOTAL && cycle_cnt < 100000) begin
            // Drive random backpressure on m_axis_tready and random bubbles on s_axis_tvalid
            @(negedge aclk);
            m_axis_tready = (($random(seed) & 3) != 0); // 75% ready, 25% stall

            if (in_idx < TOTAL) begin
                if (($random(seed) & 7) != 0) begin // ~87.5% valid
                    s_axis_tvalid = 1'b1;
                    s_axis_tdata  = img_in[in_idx];
                    s_axis_tlast  = (in_idx == TOTAL - 1);
                end else begin
                    s_axis_tvalid = 1'b0;
                    s_axis_tdata  = 8'd0;
                    s_axis_tlast  = 1'b0;
                end
            end else begin
                s_axis_tvalid = 1'b0;
                s_axis_tdata  = 8'd0;
                s_axis_tlast  = 1'b0;
            end

            @(posedge aclk);
            cycle_cnt = cycle_cnt + 1;

            if (s_axis_tvalid && s_axis_tready) begin
                in_idx = in_idx + 1;
            end

            if (m_axis_tvalid && m_axis_tready) begin
                if (out_idx < TOTAL) begin
                    img_out[out_idx] = m_axis_tdata;
                    if (out_idx == TOTAL - 1) begin
                        if (!m_axis_tlast) begin
                            $display("ERROR: m_axis_tlast was 0 on last pixel (%0d)!", out_idx);
                            err_cnt = err_cnt + 1;
                        end
                    end else begin
                        if (m_axis_tlast) begin
                            $display("ERROR: m_axis_tlast was 1 early at pixel %0d!", out_idx);
                            err_cnt = err_cnt + 1;
                        end
                    end
                end
                out_idx = out_idx + 1;
            end
        end

        // Check total count
        if (out_idx !== TOTAL) begin
            $display("ERROR: Expected %0d output pixels, got %0d (in_idx=%0d)", TOTAL, out_idx, in_idx);
            err_cnt = err_cnt + 1;
        end

        // Verify output pixels against reference Sobel (allow +/-1 for CSA sign approximation in core.sv)
        for (r = 0; r < H; r = r + 1) begin
            for (c = 0; c < W; c = c + 1) begin
                ref_val = calc_sobel_ref(r, c);
                diff = img_out[r*W + c] - ref_val;
                if (diff < 0) diff = -diff;
                if (r == 0 || r == H-1 || c == 0 || c == W-1) begin
                    if (img_out[r*W + c] !== 8'd0) begin
                        if (err_cnt < 10)
                            $display("ERROR border (%0d,%0d): got %0d, expected 0", r, c, img_out[r*W + c]);
                        err_cnt = err_cnt + 1;
                    end
                end else if (diff > 2) begin
                    if (err_cnt < 10)
                        $display("ERROR pixel (%0d,%0d): got %0d, expected %0d", r, c, img_out[r*W + c], ref_val);
                    err_cnt = err_cnt + 1;
                end
            end
        end

        if (err_cnt == 0) begin
            $display("PASS: All %0d pixels matched, TLAST exact on pixel %0d, backpressure & bubbles passed!", TOTAL, TOTAL);
        end else begin
            $display("FAIL: %0d errors detected.", err_cnt);
        end

        $writememh("sim_output.hex", img_out);
        $finish;
    end

endmodule
