module core_top (
    input  logic        clk,
    input  logic        reset_n,
    
    // 1. 호스트(CPU)가 명령을 내리는 인터페이스
    input  logic        start,
    input  logic [1:0]  mode_sel,  // 0: WS(CNN), 1: OS(Transformer)
    output logic        done,

    // 2. 외부 DRAM과 연결되는 포트 (나중에 DMA가 여기로 데이터 쏴줌)
    // (지금은 테스트를 위해 외부에서 SRAM에 쓸 수 있게 열어둠)
    input  logic        ext_we,
    input  logic [9:0]  ext_addr,
    input  logic [31:0] ext_wdata  // 4개 뱅크에 8비트씩 쪼개서 넣음
);

    // =============================================================
    // 내부 와이어 선언
    // =============================================================
    
    // AGU -> SRAM (각 뱅크별 주소와 활성화 신호)
    logic [3:0]       bank_ce;
    logic [3:0][9:0]  bank_addr;
    
    // SRAM -> SA (읽혀진 데이터)
    logic [3:0][7:0]  rdata_to_sa;

    // SA -> PPU (부분합 결과)
    logic [3:0][31:0] psum_out;
    
    // PPU -> SRAM (Write Back) - OS 모드용
    logic             ppu_we;
    logic [3:0][9:0]  ppu_waddr;
    logic [3:0][31:0] ppu_wdata; // 32비트 결과를 쪼개서 넣거나 해야 함

    // =============================================================
    // 1. AGU (The Brain): 주소를 비틀어서 생성
    // =============================================================
    // Flex-DSU의 핵심. 모드에 따라 주소 패턴을 바꿈.
    agu_unit u_agu (
        .clk(clk),
        .reset_n(reset_n),
        .start(start),
        .mode_sel(mode_sel),
        
        // To SRAM Banks
        .bank_ce(bank_ce),
        .bank_addr(bank_addr),
        
        .done(done)
    );

    // =============================================================
    // 2. Multi-bank SRAM (The Storage): 4개의 뱅크
    // =============================================================
    // 4행 데이터를 동시에 공급하기 위해 4개 인스턴스화
    genvar i;
    generate
        for (i = 0; i < 4; i++) begin : BANKS
            sram_1024x8 u_bank (
                .clk(clk),
                
                // Port A: AGU가 읽는 포트 (Read)
                .ce_a(bank_ce[i]),
                .we_a(1'b0),          // 읽기 전용
                .addr_a(bank_addr[i]),
                .rdata_a(rdata_to_sa[i]),
                
                // Port B: 외부 쓰기 or PPU Write Back (Write)
                // (우선순위: 외부 쓰기 > PPU 쓰기)
                .ce_b(ext_we | ppu_we),
                .we_b(ext_we | ppu_we),
                .addr_b(ext_we ? ext_addr : ppu_waddr[i]),
                .wdata_b(ext_we ? ext_wdata[8*i +: 8] : ppu_wdata[i][7:0]) // 간소화됨
            );
        end
    endgenerate

    // =============================================================
    // 3. Systolic Array 4x4 (The Muscle)
    // =============================================================
    // FIFO 없이 SRAM 데이터(rdata_to_sa)가 바로 꽂힘!
    systolic_array_4x4 u_sa (
        .clk(clk),
        .reset_n(reset_n),
        
        // 입력 데이터 (SRAM에서 옴)
        .in_a_rows(rdata_to_sa),
        
        // 가중치 (별도 로딩 로직 필요하지만 일단 생략)
        .weights(), 
        
        // 결과 출력
        .out_c_cols(psum_out)
    );

    // =============================================================
    // 4. Post-Processing Unit (The Finisher)
    // =============================================================
    // Accumulator + ReLU + Write Back Logic
    ppu_block u_ppu (
        .clk(clk),
        .reset_n(reset_n),
        .mode_sel(mode_sel),
        
        // SA에서 오는 입력
        .psum_in(psum_out),
        
        // SRAM으로 Write Back
        .wb_en(ppu_we),
        .wb_addr(ppu_waddr),
        .wb_data(ppu_wdata)
    );

endmodule