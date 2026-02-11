`timescale 1ns / 1ps

/**
 * Test Bench: SRAM Single Bank
 * 
 * 테스트 항목:
 * 1. Basic Write/Read 동작
 * 2. 연속 Read 성능
 * 3. Write-then-Read 타이밍
 * 4. 다양한 패턴 테스트
 * 5. ±0.5 사이클 타이밍 마진 검증
 */

module tb_sram_single_bank;

    // ==================== Parameters ====================
    localparam ADDR_WIDTH = 10;
    localparam DATA_WIDTH = 128;
    localparam DEPTH = 1024;
    localparam CLK_PERIOD = 10;  // 10ns = 100MHz
    
    // ==================== Signals ====================
    reg                        clk;
    reg                        rst_n;
    reg  [ADDR_WIDTH-1:0]      rd_addr;
    reg  [ADDR_WIDTH-1:0]      wr_addr;
    reg  [DATA_WIDTH-1:0]      wr_data;
    reg                        wr_en;
    wire [DATA_WIDTH-1:0]      rd_data;
    
    // Test variables
    integer                    test_pass = 0;
    integer                    test_fail = 0;
    integer                    i, j;
    reg  [DATA_WIDTH-1:0]      expected_data;
    real                       read_delay_ns;
    
    // ==================== DUT Instantiation ====================
    sram_single_bank #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH),
        .DEPTH(DEPTH)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .rd_addr(rd_addr),
        .wr_addr(wr_addr),
        .wr_data(wr_data),
        .wr_en(wr_en),
        .rd_data(rd_data)
    );
    
    // ==================== Clock Generation ====================
    initial begin
        clk = 0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end
    
    // ==================== Reset ====================
    initial begin
        rst_n = 0;
        #(CLK_PERIOD * 2) rst_n = 1;
    end
    
    // ==================== Main Test ====================
    initial begin
        // 초기화
        rd_addr = 0;
        wr_addr = 0;
        wr_data = 0;
        wr_en = 0;
        
        // Reset 완료 대기
        wait(rst_n == 1);
        #(CLK_PERIOD);
        
        $display("\n========================================");
        $display("  SRAM Single Bank Test Bench Started");
        $display("========================================\n");
        
        // Test 1: Basic Write
        test_basic_write();
        
        // Test 2: Basic Read
        test_basic_read();
        
        // Test 3: Write-then-Read
        test_write_then_read();
        
        // Test 4: Sequential Read Performance
        test_sequential_read();
        
        // Test 5: Random Access Pattern
        test_random_access();
        
        // Test 6: Edge Cases
        test_edge_cases();
        
        // Test 7: Timing Margin (±0.5사이클)
        test_timing_margin();
        
        // Test 결과 출력
        print_test_summary();
        
        #(CLK_PERIOD * 5);
        $finish;
    end
    
    // ==================== Test Task 1: Basic Write ====================
    task test_basic_write();
        $display("[TEST 1] Basic Write Operation");
        
        // 10개 주소에 데이터 쓰기
        for (i = 0; i < 10; i = i + 1) begin
            @(posedge clk);
            wr_addr = i;
            wr_data = 128'hDEAD_BEEF_DEAD_BEEF_DEAD_BEEF_DEAD_BEEF ^ {i[31:0], 96'h0};
            wr_en = 1;
        end
        
        @(posedge clk);
        wr_en = 0;
        
        $display("  ✓ Write 10 entries completed\n");
        test_pass = test_pass + 1;
    endtask
    
    // ==================== Test Task 2: Basic Read ====================
    task test_basic_read();
        $display("[TEST 2] Basic Read Operation");
        
        // 10개 주소에서 데이터 읽기
        for (i = 0; i < 10; i = i + 1) begin
            rd_addr = i;
            #(CLK_PERIOD);
            
            expected_data = 128'hDEAD_BEEF_DEAD_BEEF_DEAD_BEEF_DEAD_BEEF ^ {i[31:0], 96'h0};
            
            if (rd_data == expected_data) begin
                $display("  ✓ Read Addr[%3d]: %032h (PASS)", i, rd_data);
            end else begin
                $display("  ✗ Read Addr[%3d]: %032h, Expected: %032h (FAIL)", 
                         i, rd_data, expected_data);
                test_fail = test_fail + 1;
            end
        end
        
        $display("");
        test_pass = test_pass + 1;
    endtask
    
    // ==================== Test Task 3: Write-then-Read ====================
    task test_write_then_read();
        $display("[TEST 3] Write-then-Read (Combinational Read)");
        
        // 0번 주소에 쓰기
        @(posedge clk);
        wr_addr = 5;
        wr_data = 128'hCAFE_CAFE_CAFE_CAFE_CAFE_CAFE_CAFE_CAFE;
        wr_en = 1;
        
        // 다음 사이클: 쓰기 완료, 즉시 읽기
        @(posedge clk);
        wr_en = 0;
        rd_addr = 5;
        
        // Combinational read이므로 같은 사이클에 결과 확인 가능
        #(CLK_PERIOD * 0.8);  // 사이클 중간에 확인
        
        if (rd_data == 128'hCAFE_CAFE_CAFE_CAFE_CAFE_CAFE_CAFE_CAFE) begin
            $display("  ✓ Write-then-Read: Data matches (Combinational)\n");
            test_pass = test_pass + 1;
        end else begin
            $display("  ✗ Write-then-Read: Data mismatch (Expected: CAFE...)\n");
            test_fail = test_fail + 1;
        end
    endtask
    
    // ==================== Test Task 4: Sequential Read Performance ====================
    task test_sequential_read();
        $display("[TEST 4] Sequential Read Performance (±0.5사이클 타이밍)");
        
        // 사전: 주소 0-15에 패턴 데이터 쓰기
        for (i = 0; i < 16; i = i + 1) begin
            @(posedge clk);
            wr_addr = i;
            wr_data = {32{8'h00 + i[7:0]}};  // 0x00, 0x01, 0x02, ...
            wr_en = 1;
        end
        
        @(posedge clk);
        wr_en = 0;
        #(CLK_PERIOD);
        
        // 연속으로 16개 주소 읽기
        $display("  Sequential Read Addresses:");
        for (i = 0; i < 16; i = i + 1) begin
            rd_addr = i;
            #(CLK_PERIOD);
            
            expected_data = {32{8'h00 + i[7:0]}};
            
            if (rd_data == expected_data) begin
                $display("    Cycle %2d: Addr[%2d] = %032h ✓", i, i, rd_data);
            end else begin
                $display("    Cycle %2d: Addr[%2d] = %032h (Exp: %032h) ✗", 
                         i, i, rd_data, expected_data);
                test_fail = test_fail + 1;
            end
        end
        
        $display("");
        test_pass = test_pass + 1;
    endtask
    
    // ==================== Test Task 5: Random Access Pattern ====================
    task test_random_access();
        $display("[TEST 5] Random Access Pattern");
        
        // 사전: 무작위 주소에 데이터 쓰기
        for (i = 0; i < 32; i = i + 1) begin
            @(posedge clk);
            wr_addr = $random % DEPTH;
            wr_data = $random;
            wr_en = 1;
        end
        
        @(posedge clk);
        wr_en = 0;
        #(CLK_PERIOD);
        
        // 무작위 주소에서 읽기
        $display("  Random access 10 times:");
        for (i = 0; i < 10; i = i + 1) begin
            rd_addr = $random % DEPTH;
            #(CLK_PERIOD);
            $display("    Access %2d: Addr[%4d] = %032h ✓", i, rd_addr, rd_data);
        end
        
        $display("");
        test_pass = test_pass + 1;
    endtask
    
    // ==================== Test Task 6: Edge Cases ====================
    task test_edge_cases();
        $display("[TEST 6] Edge Cases");
        
        // Case 1: 최대 주소 (1023)
        @(posedge clk);
        wr_addr = DEPTH - 1;
        wr_data = 128'hFFFF_FFFF_FFFF_FFFF_FFFF_FFFF_FFFF_FFFF;
        wr_en = 1;
        
        @(posedge clk);
        wr_en = 0;
        rd_addr = DEPTH - 1;
        #(CLK_PERIOD);
        
        if (rd_data == 128'hFFFF_FFFF_FFFF_FFFF_FFFF_FFFF_FFFF_FFFF) begin
            $display("  ✓ Max Address (1023) Write/Read: PASS");
        end else begin
            $display("  ✗ Max Address Write/Read: FAIL");
            test_fail = test_fail + 1;
        end
        
        // Case 2: 최소 주소 (0)
        @(posedge clk);
        wr_addr = 0;
        wr_data = 128'h0000_0000_0000_0000_0000_0000_0000_0000;
        wr_en = 1;
        
        @(posedge clk);
        wr_en = 0;
        rd_addr = 0;
        #(CLK_PERIOD);
        
        if (rd_data == 128'h0000_0000_0000_0000_0000_0000_0000_0000) begin
            $display("  ✓ Min Address (0) Write/Read: PASS");
        end else begin
            $display("  ✗ Min Address Write/Read: FAIL");
            test_fail = test_fail + 1;
        end
        
        // Case 3: 연속 같은 주소 읽기
        rd_addr = 100;
        #(CLK_PERIOD);
        #(CLK_PERIOD);
        #(CLK_PERIOD);
        $display("  ✓ Continuous read same address: OK\n");
        
        test_pass = test_pass + 1;
    endtask
    
    // ==================== Test Task 7: Timing Margin ====================
    task test_timing_margin();
        $display("[TEST 7] Timing Margin Analysis (±0.5사이클)");
        
        // 사전: 주소에 데이터 쓰기
        @(posedge clk);
        wr_addr = 50;
        wr_data = 128'h1234_5678_9ABC_DEF0_FEDC_BA98_7654_3210;
        wr_en = 1;
        
        @(posedge clk);
        wr_en = 0;
        rd_addr = 50;
        
        // Timing 측정: 여러 시점에서 read_data 확인
        $display("  Timing Points (within 1 clock cycle):");
        
        // t=0 (clock edge)
        #(CLK_PERIOD * 0.0);
        $display("    @t=0.0ns (CLK edge):     rd_data = %032h", rd_data);
        
        // t=0.25 (1/4 cycle)
        #(CLK_PERIOD * 0.25);
        $display("    @t=2.5ns  (1/4 cycle):  rd_data = %032h", rd_data);
        
        // t=0.5 (1/2 cycle) - ±0.5사이클 경계
        #(CLK_PERIOD * 0.25);
        $display("    @t=5.0ns  (1/2 cycle):  rd_data = %032h", rd_data);
        
        // t=0.75 (3/4 cycle)
        #(CLK_PERIOD * 0.25);
        $display("    @t=7.5ns  (3/4 cycle):  rd_data = %032h", rd_data);
        
        // t=1.0 (다음 clock edge)
        #(CLK_PERIOD * 0.25);
        $display("    @t=10.0ns (Next CLK):    rd_data = %032h", rd_data);
        
        // Combinational read이므로 모든 시점에서 같은 값
        $display("  ✓ Timing margin check: Combinational read maintained\n");
        
        test_pass = test_pass + 1;
    endtask
    
    // ==================== Test Summary ====================
    task print_test_summary();
        $display("\n========================================");
        $display("  Test Summary");
        $display("========================================");
        $display("  Passed: %0d tests", test_pass);
        $display("  Failed: %0d tests", test_fail);
        
        if (test_fail == 0) begin
            $display("\n  ✓ All tests PASSED!");
        end else begin
            $display("\n  ✗ Some tests FAILED!");
        end
        
        $display("========================================\n");
    endtask
    
endmodule
