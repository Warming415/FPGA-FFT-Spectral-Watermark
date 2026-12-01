module Top (
    input           sys_clk,        
       
	 input [5:0] buttons,
     input [7:0] key   ,
	  
    output          lcd_hs,         
    output          lcd_vs,         
    output          lcd_de,         
    output  [15:0]  lcd_rgb,        
    output          lcd_bl,         
    output          lcd_rst,        
    output          lcd_pclk      
);

wire         lcd_clk_w;            
wire         locked_w;              
wire         rst_n_w;               
wire [15:0]  pixel_data_w;          
wire [10:0]  pixel_xpos_w;          
wire [10:0]  pixel_ypos_w; 

//待PLL输出稳定之后，停止复位
reg [1:0] reset_pipe = 2'b00;
always @(posedge lcd_clk_w or negedge locked_w)
    if (!locked_w) reset_pipe <= 2'b00;
    else reset_pipe <= {reset_pipe[0], 1'b1};
assign rst_n_w = reset_pipe[1];

//pll

pll u_pll(                  //时钟分频模块
	.inclk0         (sys_clk),    
	.areset         (1'b0),
    
	.c0             (lcd_clk_w),    //lcd驱动时钟  33.3Mhz
	.locked         (locked_w)
	); 

//lcd驱动模块
lcd_driver u_lcd_driver(            
    .lcd_clk        (lcd_clk_w),    
    .sys_rst_n      (rst_n_w),    

    .lcd_hs         (lcd_hs),       
    .lcd_vs         (lcd_vs),       
    .lcd_de         (lcd_de),       
    .lcd_rgb        (lcd_rgb),
    .lcd_bl         (lcd_bl),
    .lcd_rst        (lcd_rst),
    .lcd_pclk       (lcd_pclk),
    
    .pixel_data     (pixel_data_w), 
    .pixel_xpos     (pixel_xpos_w), 
    .pixel_ypos     (pixel_ypos_w)
);  

//lcd显示模块
lcd_display u_lcd_display(          
    .lcd_clk        (lcd_clk_w)   ,    
    .sys_rst_n      (rst_n_w)     ,
	 .buttons(buttons),
     .key   			  (key)         ,   
    
    .pixel_xpos     (pixel_xpos_w),
    .pixel_ypos     (pixel_ypos_w),
    .pixel_data     (pixel_data_w)
);   

endmodule //Top