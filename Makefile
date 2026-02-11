# Makefile

CC = iverilog
FLAGS = -g2012 -Wall

# 소스 경로 (src 폴더의 모든 .sv 파일 + tb 폴더의 파일)
SRC = src/*.sv
TB  = tb/tb_matrix_loader.sv 
OUT = sim/result.out

# 기본 실행
all: clean build run

# 컴파일 (주의: 아래 들여쓰기는 스페이스바가 아니라 Tab키여야 함!)
build:
	$(CC) $(FLAGS) -o $(OUT) $(SRC) $(TB)

# 실행
run:
	vvp $(OUT)

# 파형 보기
wave:
	gtkwave wave.vcd

# 청소
clean:
	rm -f $(OUT) *.vcd