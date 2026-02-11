module ppu_block (
    input  logic              clk,
    input  logic              reset_n,
    input  logic [1:0]        mode_sel,
    input  logic [3:0][31:0]  psum_in,

    //  외부에서 제어할 파라미터
    input  logic              en_relu,    // 1: ReLU 켬, 0: 끔
    input  logic [4:0]        shift_val,  // 양자화를 위한 우측 시프트 양 (0~31)

    // 2. SRAM(Bank)으로 나가는 신호 (Top-level 포트 규격 준수)
    output logic              wb_en,
    output logic [3:0][9:0]   wb_addr,
    output logic [3:0][31:0]  wb_data     // 상위 24비트는 0, 하위 8비트만 유효 데이터
);

    // 내부에서 계산된 값을 잠시 담을 와이어
    logic [3:0][31:0] relu_applied;
    logic [3:0][7:0]  quantized_data;

    // 4개의 병렬 데이터 경로 생성 (Parallel Processing)
    genvar i;
    generate
        for (i = 0; i < 4; i++) begin : PPU_LANE
            // STEP 1: ReLU (Rectified Linear Unit)
            assign relu_applied[i] = (en_relu && psum_in[i][31]) ? 32'd0 : psum_in[i];

           
            // STEP 2: Quantization & Saturation (양자화 및 포화)
            always_comb begin
                logic [31:0] shifted_temp;
                
                // 1. Scaling: 사용자가 설정한 shift_val만큼 데이터를 우측으로 밀어버림 (나눗셈 효과)
                // 궁금증: 왜 shift_val을 변수가 아닌 상수로 뒀는 지?
                // 동적 양자화 vs 정적 양자화 ppu가 들어오는 숫자마다 shift_Val을 바꾼다면 하드웨어의 복잡도 상승 
                // 메모리가 2배로 필요해질 수 있다. 
                shifted_temp = relu_applied[i] >> shift_val;

                // 2. Saturation (포화 연산): 가장 중요한 부분
                if (shifted_temp > 32'd255) begin
                    quantized_data[i] = 8'hFF; // 255로 고정
                end else begin
                    quantized_data[i] = shifted_temp[7:0]; // 안전하게 하위 8비트만 취함
                end
            end
         
            // STEP 3: Output Formatting
            // Top 모듈에서 wb_data가 32비트니까, 하위 8비트에만 데이터를 넣고
            // 나머지는 0으로 채워서 내보냄 (Zero Padding)
            assign wb_data[i] = {24'b0, quantized_data[i]};
            
            // 주소 생성 로직 (임시): 일단 0번 주소에 다 덮어쓰도록 함.
            // *실제 구현 시*: AGU나 FSM에서 카운터가 돌면서 주소를 1씩 증가시켜줘야 함.
            assign wb_addr[i] = 10'd0; 

        end
    endgenerate

    // 쓰기 활성화 신호 (임시): 항상 켜둠. 
    // *실제 구현 시*: 유효한 데이터가 나올 때만 1이 되도록 수정 필요.
    assign wb_en = 1'b1;

endmodule