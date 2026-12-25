`timescale 1ns / 1ps
`define Width 1

//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: MJA Baig
// 
// Create Date: 10/13/2026 01:20:34 PM
// Design Name: eFPGA building blocks 
// Module Name: elements
// Project Name: eFPGA
// Target Devices: ASIC
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module tb_Dlatch();
    
      logic d,en,q;
      
      DLatch dut(
          .d(d),
          .q(q),
          .enable(en)
       );
       
       
       initial
        begin
            en <= 0; d<=0; 
            #10
            en <= 1; d<=0; 
            #10
            en <= 0; d<=0; 
            #10
            en <= 0; d<=1; 
            #10
            en <= 1; d<=1; 
            #10
            en <= 0; d<=1; 
            #10
            en <= 0; d<=0; 
            #10
          $finish;
        
        end   
      
endmodule




module tb_dff;
  reg clk;
  reg WE;
  reg reset;
  reg [`Width-1:0] d;
  wire [`Width -1:0] q;

  DFF #(`Width) dut(
    .clk(clk),
    .WE(WE),
    .reset(reset),
    .d(d),
    .q(q)
  );

  // 1. Clock Generation: 10ns period (5ns HIGH, 5ns LOW)
  always #5 clk = ~clk;
  integer i;

  // 2. Stimulus Process
  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb_dff);

    // Monitor signal updates in stdout
    $monitor("Time=%0t | clk=%b reset=%b WE=%b d=%b -> q=%b", 
             $time, clk, reset, WE, d, q);

    clk = 0;
    WE  = 0;
    reset  = 1; //active low
    d   = 0;
    #5
    
    #10;
    reset = 0; d = 4'b0001;  WE = 1;       // Force reset active with d=1 to verify SR priority
    #10;
    reset = 1;             // Release reset

    #10;
    WE = 1; 
    //d = 4'b0010;      // Expect q = 1 on posedge clk
    for (i = 0; i < 5; i = i + 1) begin
      @(posedge clk);        // Wait for clock edge
      d = d + 1'b1;   // Apply vector
    end
    #10;
    d = 0;              // Expect q = 0 on posedge clk

    #10;
    WE = 0; d = 4'b0001;      // Changing d while WE=0; expect q to hold 0
    #10;

    WE = 1; d =  4'b0001;      // Enable write
    #10;                // q becomes 1
    reset = 0;             // Assert reset while WE is still active
    #10;                // SR should override WE, q becomes 0

    // End 
    #10;
    $finish;
  end

endmodule




module tb_DFF_noWE;
  reg clk;
  reg reset;
  reg [`Width-1:0] d;
  wire [`Width -1:0] q;

  DFF_noWE #(`Width) dut(
    .clk(clk),
    .reset(reset),
    .d(d),
    .q(q)
  );

  // 1. Clock Generation: 10ns period (5ns HIGH, 5ns LOW)
  always #5 clk = ~clk;
  integer i;

  // 2. Stimulus Process
  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb_DFF_noWE);

    // Monitor signal updates in stdout
    $monitor("Time=%0t | clk=%b reset=%b d=%b -> q=%b", 
             $time, clk, reset, d, q);

    clk = 0;
    reset  = 1; //active low
    d   = 0;
    #5
    
    #10;
    reset = 0; d = 4'b0001;       // Force reset active with d=1 to verify SR priority
    #10;
    reset = 1;             // Release reset

    #10;
    //d = 4'b0010;      // Expect q = 1 on posedge clk
    for (i = 0; i < 5; i = i + 1) begin
      @(posedge clk);        // Wait for clock edge
      d = d + 1'b1;   // Apply vector
    end
    #10;
    d = 0;              // Expect q = 0 on posedge clk

    #10;
    d = 4'b0001;      // Changing d while WE=0; expect q to hold 0
    #10;

    d =  4'b0001;      // Enable write
    #10;                // q becomes 1
    reset = 0;             // Assert reset while WE is still active
    #10;                // SR should override WE, q becomes 0

    // End 
    #10;
    $finish;
  end

endmodule




module tb_mux2;
  reg I0,I1,S;
  wire O;
  
  mux_2  dut(
    .I0(I0),
    .I1(I1),
    .S(S),
    .O(O)
  );
  
  always #10 S = ~S;

  // 2. Stimulus Process
  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb_mux2);

    I0 =1;I1=0;S =0;   // Apply vector
 
    #50
    $finish;
  end

endmodule




module tb_adder;
  reg a,b,cin;
  wire out,cout;
  

  adder_1_bit dut(
    .a(a),
    .b(b),
    .cin(cin),
    .out(out),
    .cout(cout)
  );
  


  // 2. Stimulus Process
  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb_adder);

     a=0;b=0;//0
    #10//
    a=0;b=0;//10
    #10//
    a=0;b=0;cin=0;//0
    #10//
    a=0;b=0;cin=1;//10
    #10//
    a=0;b=1;cin=0;//20
    #10
    a=0;b=1;cin=1;//30
    #10
    a=1;b=0;cin=0;//40
    #10
    a=1;b=0;cin=1;//50
    #10
    a=1;b=1;cin=0;//60
    #10
    a=1;b=1;cin=1;///70
    #10

 
    #100
    $finish;
  end

endmodule




module tb_mux4;
  reg I0,I1,I2,I3;
  reg [1:0]S;
  wire O;
  
  mux_4  dut(
    .I0(I0),
    .I1(I1),
    .I2(I2),
    .I3(I3),
    .S(S),
    .O(O)
  );
  
  always #10 S = ~S; // others

  // 2. Stimulus Process
  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb_mux4);

    I0 =1;I1=0;I2 =1;I3=0;S = 0;   // Apply vector
 	#10
    I0 =1;I1=0;I2 =1;I3=0;S = 1;   // Apply vector
 	#10
    I0 =1;I1=0;I2 =1;I3=0;S = 2;   // Apply vector
 	#10
    I0 =1;I1=0;I2 =1;I3=0;S = 3;   // Apply vector
 	#10
    #10
    
    I0 =0;I1=1;I2 =0;I3=1;S = 0;   // Apply vector
 	#10
    I0 =0;I1=1;I2 =0;I3=1;S = 1;   // Apply vector
 	#10
    I0 =0;I1=1;I2 =0;I3=1;S = 2;   // Apply vector
 	#10
    I0 =0;I1=1;I2 =0;I3=1;S = 3;   // Apply vector
     	#10
    #10
    
    #150
    $finish;
  end

endmodule




module tb_mux8;
  reg I0,I1,I2,I3,I4,I5,I6,I7;
  reg [2:0]S;
  wire O;
  
  mux_8  dut(
    .I0(I0),
    .I1(I1),
    .I2(I2),
    .I3(I3),
    .I4(I4),
    .I5(I5),
    .I6(I6),
    .I7(I7),
    .S(S),
    .O(O)
  );
  
  always #10 S = ~S; // others

  // 2. Stimulus Process
  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb_mux8);

    // Set 1
    I0=1; I1=0; I2=1; I3=0;
    I4=1; I5=0; I6=1; I7=0;
    
    S=0; #10
    S=1; #10
    S=2; #10
    S=3; #10
    S=4; #10
    S=5; #10
    S=6; #10
    S=7; #10
    
    // Set 2
    I0=0; I1=1; I2=0; I3=1;
    I4=0; I5=1; I6=0; I7=1;
    
    S=0; #10
    S=1; #10
    S=2; #10
    S=3; #10
    S=4; #10
    S=5; #10
    S=6; #10
    S=7; #10
    #10
    
    #150
    $finish;
  end

endmodule




module tb_demux();
    logic IN;
    logic [2:0]Select;
    logic O_0,O_1,O_2,O_3,O_4,O_5,O_6,O_7;
    
    demux_8to1 dut(
        .IN(IN),
        .Select(Select),
        .O_0(O_0),.O_1(O_1),.O_2(O_2),.O_3(O_3),.O_4(O_4),.O_5(O_5),.O_6(O_6),.O_7(O_7)
      );
    
    integer i;
    
    initial
        begin
            IN = 1; 
            for (i = 0; i < 8; i = i + 1) 
                begin
                    Select = i;  
                    #10;
                end
            #150
            $finish;
        end
endmodule




module tb_decoder;
  logic a,b,c,enable;
  logic O_0,O_1,O_2,O_3,O_4,O_5,O_6,O_7;
 
decoder_3_to_8 dut(
    .a(a),
    .b(b),
    .c(c),
    .enable(enable),
    .O_0(O_0),
    .O_1(O_1),
    .O_2(O_2),
    .O_3(O_3),
    .O_4(O_4),
    .O_5(O_5),
    .O_6(O_6),
    .O_7(O_7)
    );
                                                             

  // 2. Stimulus Process
  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb_decoder);
    
        enable = 1'b0;
        #10;
        
        enable = 1'b1;
        for (int i = 0; i < 8; i++) begin
            {a, b, c} = i;
            #10;
        end

        enable = 1'b0;
        {a, b, c} = 3'b000;
        #10;
        
        {a, b, c} = 3'b101;
        #10;
 
    #20
    $finish;
  end

endmodule




 module tb_adder_8bit;
 
 logic [7:0] a, b, Out;
 logic Cin,Cout;
 
 adder_8bit dut (.a(a), .b(b), .Cin(Cin), .Out(Out), .Cout(Cout));
 
 
 initial
    begin
     $dumpfile("dump.vcd");
     $dumpvars(0, tb_adder_8bit);
     
     a = 25; b = 15; Cin = 1;
     #10
     a = 23; b = 10; Cin = 0;
     #10
     a = 5; b = 30; Cin = 1;
     #10
     a = 8; b = 40; Cin = 1;
     #10
     a = 30; b = 34; Cin = 1;
     #10
     a = 10; b = ~5; Cin = 1; //5
     #10
     a = ~15; b = 30; Cin = 1; //15
     #10
     a = 30; b = ~34; Cin = 1; //-4
     #10
     
    $monitor("a= %d, b= %d, Cin=%d, Out= %d, Cout=%d", a,b,Cin,Out,Cout);
    $finish;
    end
 endmodule
 
 
 
 
 module tb_adder_16bit;
 
 logic [15:0] a, b, Out;
 logic Cin,Cout;
 
 adder_16bit dut (.a(a), .b(b), .Cin(Cin), .Out(Out), .Cout(Cout));
 
 
 initial
    begin
     $dumpfile("dump.vcd");
     $dumpvars(0, tb_adder_16bit);
     
     a = 125; b = 105; Cin = 1;
     #10
     a = 123; b = 100; Cin = 0;
     #10
     a = 5; b = 230; Cin = 1;
     #10
     a = 180; b = 140; Cin = 1;
     #10
     a = 130; b = 34; Cin = 1;
     #10
     a = 100; b = ~15; Cin = 1; //85
     #10
     a = 150; b = 30; Cin = 1; //-120
     #10
     a = 300; b = ~34; Cin = 1; //256
     #10
     
    $monitor("a= %d, b= %d, Cin=%d, Out= %d, Cout=%d", a,b,Cin,Out,Cout);
    
    $finish;
    end
 endmodule
 
 
 
 
 module tb_and_16bit;
 
 logic [15:0] a,b,c;
 int i;
 
 AND_16bit dut(.a(a),.b(b),.c(c));
 
 initial
    begin
        $dumpfile("dump.vcd");
        $dumpvars(0, tb_and_16bit);
        
        
        for(i = 0; i< 5; i++)
            begin
                a = $random;
                b = $random;
                #10;
            end
        
        $finish;
     
    end 
 endmodule
 
 
 
 
 module tb_OR_16bits;
 
    logic [15:0] a,b,c;
    integer i;
    
    OR_16bit dut(.a(a),.b(b),.c(c));
     
    initial 
        begin
            $dumpfile("dump.vcd");
            $dumpvars(0, tb_OR_16bits);
            
            for(i = 0; i< 5; i++)
                begin
                    a = $random;
                    b = $random;
                    #10;
                end
            
            $finish;   
        end
 
 endmodule
 
 
 
 
  module tb_Not_16bits;
 
    logic [15:0] a,c;
    integer i;
    
    NOT_16bit dut(.a(a),.c(c));
     
    initial 
        begin
            $dumpfile("dump.vcd");
            $dumpvars(0, tb_Not_16bits);
            
            for(i = 0; i< 5; i++)
                begin
                    a = $random;
                    #10;
                end
            
            $finish;   
        end
 
 endmodule
 
 
 
 
   module tb_Not_8bits;
 
    logic [7:0] a,c;
    integer i;
    
    NOT_8bit dut(.a(a),.c(c));
     
    initial 
        begin
            $dumpfile("dump.vcd");
            $dumpvars(0, tb_Not_8bits);
            
            for(i = 0; i< 5; i++)
                begin
                    a = $random;
                    #10;
                end
            $finish;   
        end
 endmodule
 
 
 
 
 module tb_AND4;
 
 logic A, B, C, D, Z;
 
 AND4 dut(.Z(Z), .A(A), .B(B), .C(C), .D(D));
 
 integer i;
 
 initial
    begin
         $dumpfile("dump.vcd");
         $dumpvars(0, tb_AND4);
            
         for(i = 0; i< 50; i++)
                begin
                     A = $random;
                     B = $random;
                     C = $random;
                     D = $random;
                    #10;
                end
            $finish;   
    end
 endmodule
 
 
 
 
  module tb_NOR4;
 
     logic A, B, C, D, Z;
     
     NOR4 dut(.Z(Z), .A(A), .B(B), .C(C), .D(D));
     
     integer i;
     
     initial
        begin
             $dumpfile("dump.vcd");
             $dumpvars(0, tb_NOR4);
                
             for(i = 0; i< 50; i++)
                    begin
                         A = $random;
                         B = $random;
                         C = $random;
                         D = $random;
                        #10;
                    end
                $finish;   
        end
 endmodule
 
 
 
 
 
   module tb_NOR2;
 
     logic A, B, Z;
     
     NOR2 dut(.Z(Z), .A(A), .B(B));
     
     integer i;
     
     initial
        begin
             $dumpfile("dump.vcd");
             $dumpvars(0, tb_NOR2);
                
             for(i = 0; i< 50; i++)
                    begin
                         A = $random;
                         B = $random;
                        #10;
                    end
                $finish;   
        end
 endmodule
 
 
 
 
   module tb_Mux8_16bit;
 
    logic [15:0] A,B,C,D,E,F,G,H;
    logic [2:0] S;
    logic [15:0] O;
     
     Mux8_16bit dut(.O(O), .A(A), .B(B), .C(C), .D(D), .E(E), .F(F), .G(G), .H(H), .S(S));
     
     integer i;
     
     initial
        begin
             $dumpfile("dump.vcd");
             $dumpvars(0, tb_Mux8_16bit);
                
             for(i = 0; i< 50; i++)
                    begin
                         A = $random;
                         B = $random;
                         C = $random;
                         D = {16{1'b1}};
                         E = $random;
                         F = $random;
                         G = $random;
                         H = $random;
                         
                         S = $random;
                        #10;
                    end
                $finish;   
        end
 endmodule
 
 
 
 
 // Testbench for Parameterized 2-input MUX
module tb_mux2_Parameterizedbit;

    parameter WIDTH = 3;

    logic [WIDTH-1:0] A, B;
    logic S;
    logic [WIDTH-1:0] O;

    mux2_Parameterizedbit #(WIDTH) dut(
        .O(O),
        .A(A),
        .B(B),
        .S(S)
    );

    integer i;

    initial
        begin
            $dumpfile("dump.vcd");
            $dumpvars(0, tb_mux2_Parameterizedbit);

            for(i = 0; i < 50; i++)
                begin
                    A = $random;
                    B = $random;
                    S = $random;
                    #10;
                end
            $finish;
        end
endmodule




  module tb_mux2_3bit;
    logic [3:0] A,B,O;
    logic S;
    
    mux2_3bit dut(.A(A), .B(B), .S(S), .O(O));
    
      integer i;
     
     initial
        begin
             $dumpfile("dump.vcd");
             $dumpvars(0, tb_mux2_3bit);
                
             for(i = 0; i< 50; i++)
                begin
                    A = $random;
                    B = $random;     
                    S = $random;
                    #10;
                    end
                $finish;   
       end
 endmodule
 
 
 
 
  
 module tb_mux2_8bit;
    logic [7:0] A,B,O;
    logic S;
    
    mux2_8bit dut(.A(A), .B(B), .S(S), .O(O));
    
      integer i;
     
     initial
        begin
             $dumpfile("dump.vcd");
             $dumpvars(0, tb_mux2_8bit);
                
             for(i = 0; i< 50; i++)
                begin
                    A = $random;
                    B = $random;     
                    S = $random;
                    #10;
                    end
                $finish;   
       end
 endmodule
 
 
 
 
  module tb_mux2_9bit;
    logic [8:0] A,B,O;
    logic S;
    
    mux2_9bit dut(.A(A), .B(B), .S(S), .O(O));
    
      integer i;
     
     initial
        begin
             $dumpfile("dump.vcd");
             $dumpvars(0, tb_mux2_9bit);
                
             for(i = 0; i< 50; i++)
                begin
                    A = $random;
                    B = $random;     
                    S = $random;
                    #10;
                    end
                $finish;   
       end
 endmodule
 
 
 
 
  module tb_mux2_16bit;
    logic [15:0] A,B,O;
    logic S;
    
    mux2_16bit dut(.A(A), .B(B), .S(S), .O(O));
    
    integer i;
     
     initial
        begin
             $dumpfile("dump.vcd");
             $dumpvars(0, tb_mux2_16bit);
                
             for(i = 0; i< 50; i++)
                begin
                    A = $random;
                    B = $random;     
                    S = $random;
                    #10;
                    end
                $finish;   
       end
 endmodule
 
 
 
   module tb_mux4_16bit;
    logic [15:0] I0,I1,I2,I3,O;
    logic [1:0]S;
    
    mux4_16bit dut(.I0(I0), .I1(I1), .I2(I2), .I3(I3), .S(S), .O(O));
    
    integer i;
     
     initial
        begin
             $dumpfile("dump.vcd");
             $dumpvars(0, tb_mux4_16bit);
                
             for(i = 0; i< 10; i++)
                begin
                    I0 = $random;
                    I1 = $random;     
                    I2 = $random;
                    I3 = $random;
                    S = $random;
                    #10;
                    end
                $finish;   
       end
 endmodule
 
 
 
 
 module tb_multiplier_8bit;
    logic [7:0] A,B;
    logic [15:0] out;
    
    multiplier_8bit dut(.A(A), .B(B), .Out(out));
    
    integer i;
     
     initial
        begin
             $dumpfile("dump.vcd");
             $dumpvars(0, tb_multiplier_8bit);
                
             for(i = 0; i< 5; i++)
                begin
                   // Positive × Positive
                A = $urandom_range(0, 127);
                B = $urandom_range(0, 127);
                #10;
        
                // Negative × Negative
                A = -$urandom_range(1, 128);
                B = -$urandom_range(1, 128);
                #10;
        
                // Positive × Negative
                A = $urandom_range(0, 127);
                B = -$urandom_range(1, 128);
                #10;
        
                // Negative × Positive
                A = -$urandom_range(1, 128);
                B = $urandom_range(0, 127);
                #10;
                end
                $finish;   
       end
    
 endmodule 
 
 
 
 
 module tb_Clb_to_CBox_Connector;
 
    logic [80-1:0]  W_output_logic;
    logic bit0_out, bit0_Mem_out, bit0_O_6, bit0_O_5, bit0_Sum_0, bit0_Sum_1, bit0_Cout_lower, bit0_Sum_2, bit0_Sum_3, bit0_Cout_upper,bit1_O_6, bit1_O_5, bit1_Sum_0, bit1_Sum_1, bit1_Cout_lower, bit1_Sum_2, bit1_Sum_3, bit1_Cout_upper, bit1_out, bit1_Mem_out,
                                  bit2_O_6, bit2_O_5, bit2_Sum_0, bit2_Sum_1, bit2_Cout_lower, bit2_Sum_2, bit2_Sum_3, bit2_Cout_upper, bit2_out, bit2_Mem_out,bit3_O_6, bit3_O_5, bit3_Sum_0, bit3_Sum_1, bit3_Cout_lower, bit3_Sum_2, bit3_Sum_3, bit3_Cout_upper, bit3_out, bit3_Mem_out,
                                  bit4_O_6, bit4_O_5, bit4_Sum_0, bit4_Sum_1, bit4_Cout_lower, bit4_Sum_2, bit4_Sum_3, bit4_Cout_upper, bit4_out, bit4_Mem_out,bit5_O_6, bit5_O_5, bit5_Sum_0, bit5_Sum_1, bit5_Cout_lower, bit5_Sum_2, bit5_Sum_3, bit5_Cout_upper, bit5_out, bit5_Mem_out,
                                  bit6_O_6, bit6_O_5, bit6_Sum_0, bit6_Sum_1, bit6_Cout_lower, bit6_Sum_2, bit6_Sum_3, bit6_Cout_upper, bit6_out, bit6_Mem_out,bit7_O_6, bit7_O_5, bit7_Sum_0, bit7_Sum_1, bit7_Cout_lower, bit7_Sum_2, bit7_Sum_3, bit7_Cout_upper, bit7_out, bit7_Mem_out;
             
        Clb_to_CBox_Connector DUT (.W_output_logic(W_output_logic),
                                    .bit0_out(bit0_out), .bit0_Mem_out(bit0_Mem_out), .bit0_O_6(bit0_O_6), .bit0_O_5(bit0_O_5), .bit0_Sum_0(bit0_Sum_0), .bit0_Sum_1(bit0_Sum_1), .bit0_Cout_lower(bit0_Cout_lower), .bit0_Sum_2(bit0_Sum_2), .bit0_Sum_3(bit0_Sum_3), .bit0_Cout_upper(bit0_Cout_upper),
                                    .bit1_O_6(bit1_O_6), .bit1_O_5(bit1_O_5), .bit1_Sum_0(bit1_Sum_0), .bit1_Sum_1(bit1_Sum_1), .bit1_Cout_lower(bit1_Cout_lower), .bit1_Sum_2(bit1_Sum_2), .bit1_Sum_3(bit1_Sum_3), .bit1_Cout_upper(bit1_Cout_upper), .bit1_out(bit1_out), .bit1_Mem_out(bit1_Mem_out), 
                                    .bit2_O_6(bit2_O_6), .bit2_O_5(bit2_O_5), .bit2_Sum_0(bit2_Sum_0), .bit2_Sum_1(bit2_Sum_1), .bit2_Cout_lower(bit2_Cout_lower), .bit2_Sum_2(bit2_Sum_2), .bit2_Sum_3(bit2_Sum_3), .bit2_Cout_upper(bit2_Cout_upper), .bit2_out(bit2_out), .bit2_Mem_out(bit2_Mem_out),
                                    .bit3_O_6(bit3_O_6), .bit3_O_5(bit3_O_5), .bit3_Sum_0(bit3_Sum_0), .bit3_Sum_1(bit3_Sum_1), .bit3_Cout_lower(bit3_Cout_lower), .bit3_Sum_2(bit3_Sum_2), .bit3_Sum_3(bit3_Sum_3), .bit3_Cout_upper(bit3_Cout_upper), .bit3_out(bit3_out), .bit3_Mem_out(bit3_Mem_out),
                                    .bit4_O_6(bit4_O_6), .bit4_O_5(bit4_O_5), .bit4_Sum_0(bit4_Sum_0), .bit4_Sum_1(bit4_Sum_1), .bit4_Cout_lower(bit4_Cout_lower), .bit4_Sum_2(bit4_Sum_2), .bit4_Sum_3(bit4_Sum_3), .bit4_Cout_upper(bit4_Cout_upper), .bit4_out(bit4_out), .bit4_Mem_out(bit4_Mem_out),
                                    .bit5_O_6(bit5_O_6), .bit5_O_5(bit5_O_5), .bit5_Sum_0(bit5_Sum_0), .bit5_Sum_1(bit5_Sum_1), .bit5_Cout_lower(bit5_Cout_lower), .bit5_Sum_2(bit5_Sum_2), .bit5_Sum_3(bit5_Sum_3), .bit5_Cout_upper(bit5_Cout_upper), .bit5_out(bit5_out), .bit5_Mem_out(bit5_Mem_out),
                                    .bit6_O_6(bit6_O_6), .bit6_O_5(bit6_O_5), .bit6_Sum_0(bit6_Sum_0), .bit6_Sum_1(bit6_Sum_1), .bit6_Cout_lower(bit6_Cout_lower), .bit6_Sum_2(bit6_Sum_2), .bit6_Sum_3(bit6_Sum_3), .bit6_Cout_upper(bit6_Cout_upper), .bit6_out(bit6_out), .bit6_Mem_out(bit6_Mem_out),
                                    .bit7_O_6(bit7_O_6), .bit7_O_5(bit7_O_5), .bit7_Sum_0(bit7_Sum_0), .bit7_Sum_1(bit7_Sum_1), .bit7_Cout_lower(bit7_Cout_lower), .bit7_Sum_2(bit7_Sum_2), .bit7_Sum_3(bit7_Sum_3), .bit7_Cout_upper(bit7_Cout_upper), .bit7_out(bit7_out), .bit7_Mem_out(bit7_Mem_out) );

        initial 
            begin
                $dumpfile("dump.vcd");
                $dumpvars(0, tb_Clb_to_CBox_Connector);
                
                #10;
                bit0_O_6        = 0 ;
                bit0_Mem_out    = 0 ;
                bit0_out        = 1 ;
                #10;
                #10;
                bit0_O_6        = 0 ;
                bit0_Mem_out    = 1 ;
                bit0_out        = 0 ;
                #10;
                #10;
                bit0_O_6        = 0 ;
                bit0_Mem_out    = 1 ;
                bit0_out        = 1 ;
                #10;
                #10;
                bit0_O_6        = 1 ;
                bit0_Mem_out    = 0 ;
                bit0_out        = 0 ;
                #10;
                $finish;
            end
 endmodule
 
 
 
 
 module tb_CBox_to_Clb_Connector;
 
    logic  [132-1:0]    E_output_logic;
    
    
   logic Cin_8_to_16, Cin_16_to_24, Cin_24_to_32, bit0_a, bit0_b, bit0_c, bit0_d, bit0_e, bit0_f, bit0_Data_in, bit0_write_en_0, bit0_write_en_1, bit0_write_en_2, bit0_write_en_3, bit0_write_en_4, bit0_write_en_5, bit0_write_en_6, 
        bit0_write_en_7, bit0_Cin_bits0, bit0_Cin_bits1, bit1_a, bit1_b, bit1_c, bit1_d, bit1_e, bit1_f, bit1_Data_in, bit1_write_en_0, bit1_write_en_1, bit1_write_en_2, bit1_write_en_3, bit1_write_en_4, bit1_write_en_5, bit1_write_en_6, 
        bit1_write_en_7, bit1_Cin_bits1, bit2_a, bit2_b, bit2_c, bit2_d, bit2_e, bit2_f, bit2_Data_in, bit2_write_en_0, bit2_write_en_1, bit2_write_en_2, bit2_write_en_3, bit2_write_en_4, bit2_write_en_5, bit2_write_en_6, bit2_write_en_7, 
        bit2_Cin_bits1, bit3_a, bit3_b, bit3_c, bit3_d, bit3_e, bit3_f, bit3_Data_in, bit3_write_en_0, bit3_write_en_1, bit3_write_en_2, bit3_write_en_3, bit3_write_en_4, bit3_write_en_5, bit3_write_en_6, bit3_write_en_7, bit3_Cin_bits1, 
        bit4_a, bit4_b, bit4_c, bit4_d, bit4_e, bit4_f, bit4_Data_in,  bit4_write_en_0, bit4_write_en_1, bit4_write_en_2, bit4_write_en_3, bit4_write_en_4, bit4_write_en_5, bit4_write_en_6, bit4_write_en_7, bit4_Cin_bits1, bit5_a, bit5_b,
         bit5_c, bit5_d, bit5_e, bit5_f, bit5_Data_in, bit5_write_en_0, bit5_write_en_1, bit5_write_en_2, bit5_write_en_3, bit5_write_en_4, bit5_write_en_5, bit5_write_en_6, bit5_write_en_7,  bit5_Cin_bits1, bit6_a, bit6_b, bit6_c, bit6_d,
          bit6_e, bit6_f, bit6_Data_in, bit6_write_en_0, bit6_write_en_1, bit6_write_en_2, bit6_write_en_3, bit6_write_en_4, bit6_write_en_5, bit6_write_en_6, bit6_write_en_7, bit6_Cin_bits1, bit7_a, bit7_b, bit7_c, bit7_d, bit7_e, bit7_f, 
          bit7_Data_in, bit7_write_en_0, bit7_write_en_1, bit7_write_en_2, bit7_write_en_3, bit7_write_en_4, bit7_write_en_5, bit7_write_en_6, bit7_write_en_7, bit7_Cin_bits1;
 
 
      
 
         
         CBox_to_Clb_Connector dut (
             .E_output_logic(E_output_logic),
         
             .Cin_8_to_16(Cin_8_to_16), .Cin_16_to_24(Cin_16_to_24), .Cin_24_to_32(Cin_24_to_32),
         
             .bit0_a(bit0_a), .bit0_b(bit0_b), .bit0_c(bit0_c), .bit0_d(bit0_d), .bit0_e(bit0_e), .bit0_f(bit0_f), .bit0_Data_in(bit0_Data_in), .bit0_write_en_0(bit0_write_en_0), .bit0_write_en_1(bit0_write_en_1), .bit0_write_en_2(bit0_write_en_2), .bit0_write_en_3(bit0_write_en_3), .bit0_write_en_4(bit0_write_en_4), .bit0_write_en_5(bit0_write_en_5), .bit0_write_en_6(bit0_write_en_6), .bit0_write_en_7(bit0_write_en_7), .bit0_Cin_bits0(bit0_Cin_bits0), .bit0_Cin_bits1(bit0_Cin_bits1),
         
             .bit1_a(bit1_a), .bit1_b(bit1_b), .bit1_c(bit1_c), .bit1_d(bit1_d), .bit1_e(bit1_e), .bit1_f(bit1_f), .bit1_Data_in(bit1_Data_in), .bit1_write_en_0(bit1_write_en_0), .bit1_write_en_1(bit1_write_en_1), .bit1_write_en_2(bit1_write_en_2), .bit1_write_en_3(bit1_write_en_3), .bit1_write_en_4(bit1_write_en_4), .bit1_write_en_5(bit1_write_en_5), .bit1_write_en_6(bit1_write_en_6), .bit1_write_en_7(bit1_write_en_7), .bit1_Cin_bits1(bit1_Cin_bits1),
         
             .bit2_a(bit2_a), .bit2_b(bit2_b), .bit2_c(bit2_c), .bit2_d(bit2_d), .bit2_e(bit2_e), .bit2_f(bit2_f), .bit2_Data_in(bit2_Data_in), .bit2_write_en_0(bit2_write_en_0), .bit2_write_en_1(bit2_write_en_1), .bit2_write_en_2(bit2_write_en_2), .bit2_write_en_3(bit2_write_en_3), .bit2_write_en_4(bit2_write_en_4), .bit2_write_en_5(bit2_write_en_5), .bit2_write_en_6(bit2_write_en_6), .bit2_write_en_7(bit2_write_en_7), .bit2_Cin_bits1(bit2_Cin_bits1),
         
             .bit3_a(bit3_a), .bit3_b(bit3_b), .bit3_c(bit3_c), .bit3_d(bit3_d), .bit3_e(bit3_e), .bit3_f(bit3_f), .bit3_Data_in(bit3_Data_in), .bit3_write_en_0(bit3_write_en_0), .bit3_write_en_1(bit3_write_en_1), .bit3_write_en_2(bit3_write_en_2), .bit3_write_en_3(bit3_write_en_3), .bit3_write_en_4(bit3_write_en_4), .bit3_write_en_5(bit3_write_en_5), .bit3_write_en_6(bit3_write_en_6), .bit3_write_en_7(bit3_write_en_7), .bit3_Cin_bits1(bit3_Cin_bits1),
         
             .bit4_a(bit4_a), .bit4_b(bit4_b), .bit4_c(bit4_c), .bit4_d(bit4_d), .bit4_e(bit4_e), .bit4_f(bit4_f), .bit4_Data_in(bit4_Data_in), .bit4_write_en_0(bit4_write_en_0), .bit4_write_en_1(bit4_write_en_1), .bit4_write_en_2(bit4_write_en_2), .bit4_write_en_3(bit4_write_en_3), .bit4_write_en_4(bit4_write_en_4), .bit4_write_en_5(bit4_write_en_5), .bit4_write_en_6(bit4_write_en_6), .bit4_write_en_7(bit4_write_en_7), .bit4_Cin_bits1(bit4_Cin_bits1),
         
             .bit5_a(bit5_a), .bit5_b(bit5_b), .bit5_c(bit5_c), .bit5_d(bit5_d), .bit5_e(bit5_e), .bit5_f(bit5_f), .bit5_Data_in(bit5_Data_in), .bit5_write_en_0(bit5_write_en_0), .bit5_write_en_1(bit5_write_en_1), .bit5_write_en_2(bit5_write_en_2), .bit5_write_en_3(bit5_write_en_3), .bit5_write_en_4(bit5_write_en_4), .bit5_write_en_5(bit5_write_en_5), .bit5_write_en_6(bit5_write_en_6), .bit5_write_en_7(bit5_write_en_7), .bit5_Cin_bits1(bit5_Cin_bits1),
         
             .bit6_a(bit6_a), .bit6_b(bit6_b), .bit6_c(bit6_c), .bit6_d(bit6_d), .bit6_e(bit6_e), .bit6_f(bit6_f), .bit6_Data_in(bit6_Data_in), .bit6_write_en_0(bit6_write_en_0), .bit6_write_en_1(bit6_write_en_1), .bit6_write_en_2(bit6_write_en_2), .bit6_write_en_3(bit6_write_en_3), .bit6_write_en_4(bit6_write_en_4), .bit6_write_en_5(bit6_write_en_5), .bit6_write_en_6(bit6_write_en_6), .bit6_write_en_7(bit6_write_en_7), .bit6_Cin_bits1(bit6_Cin_bits1),
         
             .bit7_a(bit7_a), .bit7_b(bit7_b), .bit7_c(bit7_c), .bit7_d(bit7_d), .bit7_e(bit7_e), .bit7_f(bit7_f), .bit7_Data_in(bit7_Data_in), .bit7_write_en_0(bit7_write_en_0), .bit7_write_en_1(bit7_write_en_1), .bit7_write_en_2(bit7_write_en_2), .bit7_write_en_3(bit7_write_en_3), .bit7_write_en_4(bit7_write_en_4), .bit7_write_en_5(bit7_write_en_5), .bit7_write_en_6(bit7_write_en_6), .bit7_write_en_7(bit7_write_en_7), .bit7_Cin_bits1(bit7_Cin_bits1)
         );
         
 
 
 
            initial                                             
               begin                                           
                   $dumpfile("dump.vcd");                      
                   $dumpvars(0, tb_CBox_to_Clb_Connector); 
                   
                   E_output_logic = 5;
                   #10;
                   E_output_logic = 7;
                   #10;
                   E_output_logic = 11;
                   #10;
                   $finish;
                   
                   
                   
                   
                   
               end       
 
 
 
 
 
 
 
 
 endmodule




 module tb_CBox_to_Dsp_Connector;

    logic [67-1:0] E_output_logic;
    logic [7:0]    A, B, C, D, E, F;
    logic [15:0]   G;
    logic [2:0]    ALU_mode;
    int i, v, errors;

        CBox_to_Dsp_Connector DUT (.E_output_logic(E_output_logic),
                                   .A(A), .B(B), .C(C), .D(D), .E(E), .F(F), .G(G),
                                   .ALU_mode(ALU_mode) );

        initial
            begin
                $dumpfile("dump.vcd");
                $dumpvars(0, tb_CBox_to_Dsp_Connector);
                errors = 0;

                // random vectors
                for (v = 1; v <= 8; v = v + 1)
                    begin
                        for (i = 0; i <= 66; i = i + 1)
                            E_output_logic[i] = ($urandom_range(1,0) == 1);
                        #10;
                        if ({ALU_mode, G, F, E, D, C, B, A} !== E_output_logic)
                            errors++;
                        $display("tb_CBox_to_Dsp_Connector vector %0d: E_output_logic=%h -> A=%h B=%h C=%h D=%h E=%h F=%h G=%h ALU_mode=%b", v, E_output_logic, A, B, C, D, E, F, G, ALU_mode);
                    end

                // walking one
                for (i = 0; i <= 66; i = i + 1)
                    begin
                        E_output_logic = '0;
                        E_output_logic[i] = 1'b1;
                        #1;
                        if ({ALU_mode, G, F, E, D, C, B, A} !== E_output_logic)
                            errors++;
                    end

                if (errors == 0)
                    $display("tb_CBox_to_Dsp_Connector: PASS (all 67 bits map to the right DSP input)");
                else
                    $display("tb_CBox_to_Dsp_Connector: FAIL, %0d errors", errors);
                $finish;
            end

 endmodule




 module tb_Dsp_to_CBox_Connector;

    logic [50-1:0] W_output_logic;
    logic [15:0]   ALU_DSP_Out, Out1, Out2;
    logic          ALU_DSP_Cout, ZeroFlag;
    logic [49:0]   pattern;
    int i, v, errors;

        Dsp_to_CBox_Connector DUT (.W_output_logic(W_output_logic),
                                   .ALU_DSP_Out(ALU_DSP_Out), .ALU_DSP_Cout(ALU_DSP_Cout),
                                   .Out1(Out1), .Out2(Out2), .ZeroFlag(ZeroFlag) );

        initial
            begin
                $dumpfile("dump.vcd");
                $dumpvars(0, tb_Dsp_to_CBox_Connector);
                errors = 0;

                // random vectors
                for (v = 1; v <= 8; v = v + 1)
                    begin
                        ALU_DSP_Out  = $urandom_range(16'hFFFF, 0);
                        Out1         = $urandom_range(16'hFFFF, 0);
                        Out2         = $urandom_range(16'hFFFF, 0);
                        ALU_DSP_Cout = ($urandom_range(1,0) == 1);
                        ZeroFlag     = ($urandom_range(1,0) == 1);
                        #10;
                        if (W_output_logic !== {ZeroFlag, Out2, Out1, ALU_DSP_Cout, ALU_DSP_Out})
                            errors++;
                        $display("tb_Dsp_to_CBox_Connector vector %0d: ALU_DSP_Out=%h ALU_DSP_Cout=%b Out1=%h Out2=%h ZeroFlag=%b -> W_output_logic=%h", v, ALU_DSP_Out, ALU_DSP_Cout, Out1, Out2, ZeroFlag, W_output_logic);
                    end

                // walking one
                for (i = 0; i <= 49; i = i + 1)
                    begin
                        pattern = '0;
                        pattern[i] = 1'b1;
                        {ZeroFlag, Out2, Out1, ALU_DSP_Cout, ALU_DSP_Out} = pattern;
                        #1;
                        if (W_output_logic !== pattern)
                            errors++;
                    end

                if (errors == 0)
                    $display("tb_Dsp_to_CBox_Connector: PASS (all 50 DSP outputs land on the right W line)");
                else
                    $display("tb_Dsp_to_CBox_Connector: FAIL, %0d errors", errors);
                $finish;
            end

 endmodule
