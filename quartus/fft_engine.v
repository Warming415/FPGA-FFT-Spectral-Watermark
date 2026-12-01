// 64 x 64 row/column FFT. RAM stores signed real and imaginary components.
module fft_engine (
    input lcd_clk,
    input sys_rst_n,
    input use_marked,
    input [11:0] screen_addr,
    input [20:0] source,
    output reg [11:0] index,
    output reg [7:0] level,
    output ready
);
    reg [3:0] state;
    reg [31:0] twiddle [0:31];
    initial $readmemh("twiddle.hex", twiddle);
    localparam START = 0,LOAD_REQ = 1,LOAD = 2,READ_A = 3,READ_B = 4,PRODUCT = 5,
    ROTATE = 6,WRITE_A = 7,WRITE_B = 8,OUT_REQ = 9,OUT_WRITE = 10,DONE = 11;
    reg selected,column;
    reg [2:0] stage;
    reg [5:0] line_no;
    reg [4:0] pair_no;
    wire [5:0] half_size = 6'd1<<stage;
    wire [5:0] offset = pair_no&(half_size-1'b1);
    wire [5:0] first = ((pair_no-offset)<<1)+offset;
    wire [5:0] second = first+half_size;
    wire [11:0] addr_a = column?{first,line_no}:{line_no,first};
    wire [11:0] addr_b = column?{second,line_no}:{line_no,second};
    function [5:0] reverse6(input [5:0] v);
    integer i;
    begin
        for(i = 0;         i<6;         i = i+1)reverse6[i] = v[5-i];
    end
    endfunction
    reg [45:0] ram[0:4095];
    reg [45:0] word_q;
    wire [11:0] read_addr = state==READ_A?addr_a:state==READ_B?addr_b:index;
    always @(posedge lcd_clk) word_q <= ram[read_addr];
    reg signed [22:0] ar,ai,tr,ti;
    wire signed [22:0] br = word_q[45:23], bi = word_q[22:0];
    wire [4:0] phase = offset<<(5-stage);
    wire signed [15:0] wr = twiddle[phase][31:16],wi = twiddle[phase][15:0];
    reg signed [38:0] rr,ii,ri,ir;
    wire [4:0] blue = selected?source[4:0]:source[9:5];
    wire [22:0] plus_r = ar+tr, plus_i = ai+ti,minus_r = ar-tr,minus_i = ai-ti;
    wire [11:0] write_addr = state==LOAD?{reverse6(index[11:6]),reverse6(index[5:0])}:state==WRITE_A?addr_a:addr_b;
    wire [45:0] write_data = state==LOAD?{14'b0,blue,4'b0,23'b0}:state==WRITE_A?{plus_r,plus_i}:{minus_r,minus_i};
    always @(posedge lcd_clk) if(state==LOAD || state==WRITE_A || state==WRITE_B)ram[write_addr] <= write_data;
    wire [22:0] abs_r = br<0?-br:br,abs_i = bi<0?-bi:bi;
    wire [23:0] amplitude = abs_r+abs_i;
    reg [7:0] spectrum[0:4095];
    always @(posedge lcd_clk) begin
        if(state==OUT_WRITE)spectrum[index] <= {(amplitude >= 2128), (amplitude >= 8192 ? 7'd127 : amplitude[12:6])};
        level <= spectrum[screen_addr ^ 12'h820];
    end
    always @(posedge lcd_clk or negedge sys_rst_n)
    if(!sys_rst_n)begin
        state <= START;
        selected <= 0;
        index <= 0;
    end
    else case(state)
        START:begin
            selected <= use_marked;
            index <= 0;
            state <= LOAD_REQ;
        end
        LOAD_REQ:state <= LOAD;
        LOAD:begin
            index <= index+1'b1;
            state <= LOAD_REQ;
            if(index==4095)begin
                column <= 0;
                stage <= 0;
                line_no <= 0;
                pair_no <= 0;
                state <= READ_A;
            end
        end
        READ_A:state <= READ_B;
        READ_B:begin
            ar <= br;
            ai <= bi;
            state <= PRODUCT;
        end
        PRODUCT:begin
            rr <= br*wr;
            ii <= bi*wi;
            ri <= br*wi;
            ir <= bi*wr;
            state <= ROTATE;
        end
        ROTATE:begin
            tr <= (rr-ii+2048)>>>12;
            ti <= (ri+ir+2048)>>>12;
            state <= WRITE_A;
        end
        WRITE_A:state <= WRITE_B;
        WRITE_B:begin
            state <= READ_A;
            pair_no <= pair_no+1'b1;
            if(pair_no==31)begin
                line_no <= line_no+1'b1;
                if(line_no==63)begin
                    stage <= stage+1'b1;
                    if(stage==5)begin
                        stage <= 0;
                        column <= 1;
                        if(column)begin
                            index <= 0;
                            state <= OUT_REQ;
                        end
                    end
                end
            end
        end
        OUT_REQ:state <= OUT_WRITE;
        OUT_WRITE:begin
            index <= index+1'b1;
            state <= index==4095?DONE:OUT_REQ;
        end
        DONE:if(use_marked!=selected)state <= START;
        default:state <= START;
    endcase
    assign ready = state == DONE && selected == use_marked;
endmodule
