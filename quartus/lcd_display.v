// A0..A5 select a persistent view. B1:B0 retain the original four modes.
module lcd_display (
    input lcd_clk,
    input sys_rst_n,
    input [7:0] key,
    input [5:0] buttons,
    input [10:0] pixel_xpos,
    input [10:0] pixel_ypos,
    output [15:0] pixel_data
);
    localparam ORIGINAL = 0, MARKED = 1, ORIGINAL_FFT = 2,
               MARKED_FFT = 3, DIFFERENCE = 4, ZOOM = 5;

    reg [5:0] button_meta, button_sync, previous_buttons;
    reg [1:0] switch_meta, switch_sync, previous_switches;
    reg [2:0] view;
    wire [5:0] pressed = button_sync & ~previous_buttons;

    always @(posedge lcd_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            button_meta <= 0;
            button_sync <= 0;
            previous_buttons <= 0;
            switch_meta <= 0;
            switch_sync <= 0;
            previous_switches <= 0;
            view <= ORIGINAL;
        end else begin
            button_meta <= buttons;
            button_sync <= button_meta;
            previous_buttons <= button_sync;
            switch_meta <= key[1:0];
            switch_sync <= switch_meta;
            previous_switches <= switch_sync;
            if      (pressed[0]) view <= ORIGINAL;
            else if (pressed[1]) view <= MARKED;
            else if (pressed[2]) view <= ORIGINAL_FFT;
            else if (pressed[3]) view <= MARKED_FFT;
            else if (pressed[4]) view <= DIFFERENCE;
            else if (pressed[5]) view <= ZOOM;
            else if (switch_sync != previous_switches)
                view <= {1'b0, switch_sync};
        end
    end

    // In zoom mode, each of the 32 x 5 measured frequency bins fills 16 x 16 pixels.
    wire zoom = view == ZOOM;
    // Both switches down compensate for the observed half-turn.
    reg [1:0] direction_meta, direction_sync;
    always @(posedge lcd_clk) begin
        direction_meta <= key[4:3];
        direction_sync <= direction_meta;
    end
    wire [10:0] screen_x = direction_sync[0] ? pixel_xpos : 11'd799 - pixel_xpos;
    wire [10:0] screen_y = direction_sync[1] ? pixel_ypos : 11'd479 - pixel_ypos;
    wire in_image = screen_x >= 208 && screen_x < 592 &&
                    screen_y >= 48 && screen_y < 432;
    wire in_glyph = screen_x >= 144 && screen_x < 656 &&
                    screen_y >= 200 && screen_y < 280;
    wire [5:0] x = zoom ? 16 + ((screen_x - 144) >> 4) : (screen_x - 208) / 6;
    wire [5:0] y = zoom ? 8 + ((screen_y - 200) >> 4) : (screen_y - 48) / 6;
    wire [11:0] address = {y, x};

    // Native LCD resolution, 4 bits of antialiasing per screen pixel.
    wire [8:0] art_x = screen_x - 208;
    wire [8:0] art_y = screen_y - 48;
    wire [17:0] art_address = in_image ? art_y * 384 + art_x : 0;
    reg [3:0] art [0:147455];
    reg [3:0] shade;
    initial $readmemh("detail.hex", art);
    always @(posedge lcd_clk) shade <= art[art_address];
    reg dim_meta, dim_sync;
    always @(posedge lcd_clk) begin
        dim_meta <= key[2];
        dim_sync <= dim_meta;
    end
    reg [15:0] base_color;
    always @* begin
        case (shade)
            4'd0: base_color = dim_sync ? 16'h7bd0 : 16'had55;
            4'd1: base_color = dim_sync ? 16'h738f : 16'ha4f4;
            4'd2: base_color = dim_sync ? 16'h6b4e : 16'h94b3;
            4'd3: base_color = dim_sync ? 16'h632d : 16'h8c52;
            4'd4: base_color = dim_sync ? 16'h5aed : 16'h7c12;
            4'd5: base_color = dim_sync ? 16'h52ac : 16'h73b1;
            4'd6: base_color = dim_sync ? 16'h4a6b : 16'h6b50;
            4'd7: base_color = dim_sync ? 16'h422a : 16'h5b0f;
            4'd8: base_color = dim_sync ? 16'h3a09 : 16'h52ae;
            4'd9: base_color = dim_sync ? 16'h31c8 : 16'h426d;
            4'd10: base_color = dim_sync ? 16'h2987 : 16'h3a0c;
            4'd11: base_color = dim_sync ? 16'h2146 : 16'h31ab;
            4'd12: base_color = dim_sync ? 16'h1906 : 16'h216b;
            4'd13: base_color = dim_sync ? 16'h10e5 : 16'h190a;
            4'd14: base_color = dim_sync ? 16'h08a4 : 16'h08c9;
            4'd15: base_color = dim_sync ? 16'h0063 : 16'h0068;
            default: base_color = 16'hffff;
        endcase
    end

    reg [20:0] pixels [0:4095];
    initial $readmemh("pixels.hex", pixels);
    wire [11:0] source_address;
    reg [20:0] display_pixel, source_pixel;
    reg visible;
    reg [2:0] display_view;
    always @(posedge lcd_clk) begin
        display_pixel <= pixels[address];
        source_pixel <= pixels[source_address];
        visible <= zoom ? in_glyph : in_image;
        display_view <= view;
    end

    wire [7:0] brightness;
    wire ready;
    wire use_marked = view == MARKED || view == MARKED_FFT || zoom;
    fft_engine fft (
        .lcd_clk(lcd_clk), .sys_rst_n(sys_rst_n), .use_marked(use_marked),
        .screen_addr(address), .source(source_pixel), .index(source_address),
        .level(brightness), .ready(ready)
    );

    wire [4:0] before_blue = display_pixel[9:5];
    wire [4:0] after_blue = display_pixel[4:0];
    wire [4:0] delta = before_blue >= after_blue ?
                       before_blue - after_blue : after_blue - before_blue;
    wire [4:0] gain = delta >= 4 ? 31 : delta << 3;
    wire [15:0] difference_rgb = {gain, gain, gain[4], gain};
    reg glyph_region;
    always @(posedge lcd_clk)
        glyph_region <= x >= 16 && x < 48 && y >= 8 && y < 13;
    wire [7:0] peak_level = dim_sync ? 112 : 160;
    wire [7:0] gray = glyph_region ? (brightness[7] ? peak_level : 0)
                                  : {2'b00, brightness[6:1]};
    wire [15:0] spectrum_rgb = {gray[7:3], gray[7:2], gray[7:3]};
    wire [4:0] marked_blue = base_color[4:0] + after_blue - before_blue;
    reg [15:0] color;
    always @* begin
        case (display_view)
            ORIGINAL:   color = base_color;
            MARKED:     color = {base_color[15:5], marked_blue};
            DIFFERENCE: color = difference_rgb;
            default:    color = ready ? spectrum_rgb : 16'h0000;
        endcase
    end
    assign pixel_data = visible ? color : 16'h0000;
endmodule
