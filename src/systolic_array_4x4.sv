module systolic_array_4x4 (
    input  logic               clk,
    input  logic               reset_n,
    input  logic               clear,
    
    // 4행(Row)으로 들어오는 입력 데이터 (왼쪽 -> 오른쪽)
    input  logic signed [7:0]  in_a_rows [0:3],
    input  logic               in_en_rows [0:3],

    // 4x4 격자의 모든 가중치 (고정값)
    // [ROW][COL] 형태로 접근
    input  logic signed [7:0]  weights [0:3][0:3],

    // 아래쪽으로 쏟아지는 최종 결과 (Psum)
    // 각 열(Column)마다 32비트 결과가 나옴
    output logic signed [31:0] out_c_cols [0:3] 
);

    // [설계 힌트]
    // Psum은 위에서 아래로 흐른다.
    // 맨 윗줄(Row 0)의 Psum 입력은 0이어야 한다.
    // Row 0의 출력이 Row 1의 입력이 되고... 
    // Row 3의 출력이 최종 결과(out_c_cols)가 된다.

    // Psum을 전달할 수직(Vertical) 와이어 선언
    // [Rows+1][Cols] : 5행 4열의 와이어 필요 (맨 위 0입력 포함)
    logic signed [31:0] psum_vertical_wire [0:4][0:3]; 

    // 가로(Horizontal) 와이어 선언 (Activation 전달용)
    // [Rows][Cols+1] : 4행 5열의 와이어 필요
    logic signed [7:0]  act_horizontal_wire [0:3][0:4];
    logic               en_horizontal_wire  [0:3][0:4];

    // -------------------------------------------------------
    // [숙제 1] 와이어 초기화 및 연결
    // -------------------------------------------------------
    genvar r, c;
    generate
        // 1. 맨 왼쪽 입력 연결 (Input -> Wire[r][0])
        for (r = 0; r < 4; r++) begin
            assign act_horizontal_wire[r][0] = in_a_rows[r];
            assign en_horizontal_wire[r][0]  = in_en_rows[r];
        end

        // 2. 맨 위쪽 Psum 초기화 (0 -> Wire[0][c])
        for (c = 0; c < 4; c++) begin
            assign psum_vertical_wire[0][c] = 32'sd0; 
        end
        
        // 3. 4x4 PE(Processing Element) 격자 생성
        for (r = 0; r < 4; r++) begin : ROW
            for (c = 0; c < 4; c++) begin : COL

            mac_unit u_mac (
            .clk(clk), 
            .reset_n(reset_n), 
            .in_en(en_horizontal_wire[r][c]), 
            .clear(clear),
            .in_a(act_horizontal_wire[r][c]),
            .in_b(weights[r][c]),
            .in_psum_from_top(psum_vertical_wire[r][c]),
            .out_psum(psum_vertical_wire[r+1][c]),
            .out_a(act_horizontal_wire[r][c+1]),
            .out_en(en_horizontal_wire[r][c+1])
            );
                
            end
        end
    endgenerate

    // 최종 출력 연결 (맨 아랫줄 와이어 -> output port)
    generate
        for (c = 0; c < 4; c++) begin
            assign out_c_cols[c] = psum_vertical_wire[4][c];
        end
    endgenerate

endmodule
