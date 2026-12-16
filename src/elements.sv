`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: MJA Baig
// 
// Create Date: 10/13/2026 10:41:44 AM
// Design Name: 
// Module Name: Basic Blocks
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


//D latch
module DLatch#(
	parameter WIDTH = 1
)(
   input logic [WIDTH-1:0]d,
   input logic enable,
   output logic [WIDTH-1:0]q
    );
    
    always_latch
        begin 
           if (enable) q <= d ;
        end
endmodule




//DFF
module DFF #(
	parameter WIDTH = 1
)
  (clk,WE,reset, d,q);
  input wire clk,WE,reset;
  input wire [WIDTH-1:0] d;
  output reg [WIDTH-1:0] q;
  
//  always@(posedge clk) 
//    begin
//      q <= (SR == 1'b1)? {WIDTH{1'b0}}  :   // if reset 
//     	   (WE == 1'b1)? d     :  q ;   //if WE take d otherwise keep q
      
//    end 
    
    always_ff@(posedge clk or negedge reset)
        begin
            q <= (reset == 0)  ? {WIDTH{1'b0}} :  
                 (clk & WE)    ? d             :
                                 q             ;   
        end
  endmodule
  
  
  
  
  //DFF_without WE
module DFF_noWE #(
	parameter WIDTH = 1
)
  (clk,reset, d,q);
  input wire clk,reset;
  input wire [WIDTH-1:0] d;
  output reg [WIDTH-1:0] q;

    always_ff@(posedge clk or negedge reset)
        begin
            q <= (reset == 0)  ? {WIDTH{1'b0}} :  
                 (clk )    ? d             :
                             q             ;   
        end
  endmodule




//2:1 mux 
module mux_2 (I0,I1,S,O);
  input wire I0,I1;
  input wire S;
  output reg O;
    
    assign O = (S == 0)? I0 : I1;

 endmodule




//4:1 mux 
module mux_4 (I0,I1,I2,I3,S,O);
  input wire I0,I1,I3,I2;
  input wire [1:0]S;
  output wire O;
  
      assign O = (S == 3)? I3 : 
                 (S == 2)? I2 : 
                 (S == 1)? I1 : 
                           I0 ;  
 endmodule




//8:1 mux 
module mux_8 (I0,I1,I2,I3,I4,I5,I6,I7,S,O);
  input wire I0,I1,I2,I3,I4,I5,I6,I7;
  input wire [2:0]S;
  output wire O;
  
      assign O = (S == 7)? I7 : 
                 (S == 6)? I6 : 
                 (S == 5)? I5 : 
                 (S == 4)? I4 :
                 (S == 3)? I3 : 
                 (S == 2)? I2 : 
                 (S == 1)? I1 : 
                           I0 ;  
 endmodule




//adder
module adder_1_bit(a,b,cin,out,cout);
  
  input wire a,b,cin;
  output wire cout,out;
  
  wire a_xor_b, a_and_b;
  wire stage_2_and_out;
  
      //stage 1 - half adder
      xor gate_xor_stage_1(a_xor_b,a,b);
      and gate_and_stage_1(a_and_b,a,b);
      
      //stage 2 - full adder
      xor gate_xor_stage_2(out,a_xor_b,cin);
      and gate_and_stage_2(stage_2_and_out,a_xor_b,cin); 
      
      //stage 3 - carry out
      or gate_or_stage3(cout,stage_2_and_out,a_and_b );
  
  
endmodule




//demux 
module demux_8to1(IN,Select,O_0,O_1,O_2,O_3,O_4,O_5,O_6,O_7 );
    input logic IN;
    input logic [2:0]Select;
    output logic O_0,O_1,O_2,O_3,O_4,O_5,O_6,O_7;
   
    
   always_comb
    begin
        O_0  = 1'b0; O_1  = 1'b0; O_2  = 1'b0; O_3  = 1'b0;O_4  = 1'b0; O_5  = 1'b0; O_6  = 1'b0; O_7 = 1'b0;
        case(Select)
            3'b000 : O_0 = IN;
            3'b001 : O_1 = IN;
            3'b010 : O_2 = IN;
            3'b011 : O_3 = IN;
            3'b100 : O_4 = IN;
            3'b101 : O_5 = IN;
            3'b110 : O_6 = IN;
            3'b111 : O_7 = IN; 
         endcase    
    end
endmodule




//decoder
module decoder_3_to_8(a,b,c,enable,O_0,O_1,O_2,O_3,O_4,O_5,O_6,O_7);

input logic a,b,c; 
input logic enable;
output logic O_0,O_1,O_2,O_3,O_4,O_5,O_6,O_7;


//wires
logic NOTa, NOTb, NOTc;
logic nand_out_0 , nand_out_1, nand_out_2, nand_out_3, nand_out_4, nand_out_5, nand_out_6, nand_out7;

        
  
//stage 1
not (NOTa, a);
not (NOTb, b);
not (NOTc, c);
not (NOTenable, enable);



//stage 2
nand (nand_out_0,NOTc,NOTb,NOTa);  //000
nand (nand_out_1,NOTc,NOTb,a); //001
nand (nand_out_2,NOTc,b,NOTa);//010
nand (nand_out_3,NOTc,b,a);//011
nand (nand_out_4,c,NOTb,NOTa);//100
nand (nand_out_5,c,NOTb,a);//101
nand (nand_out_6,c,b,NOTa);//110
nand (nand_out_7,c,b,a);//111

//stage 3
nor (O_0, nand_out_0, NOTenable);
nor (O_1, nand_out_1, NOTenable);
nor (O_2, nand_out_2, NOTenable);
nor (O_3, nand_out_3, NOTenable);
nor (O_4, nand_out_4, NOTenable);
nor (O_5, nand_out_5, NOTenable);
nor (O_6, nand_out_6, NOTenable);
nor (O_7, nand_out_7, NOTenable);


endmodule




//16bit adder
module adder_16bit(a, b, Cin, Out, Cout);
    
    input logic [15:0] a,b;
    input logic Cin;
    output logic [15:0] Out;
    output logic Cout;
    
    logic Int_Cout_0, Int_Cout_1, Int_Cout_2, Int_Cout_3, Int_Cout_4, Int_Cout_5, Int_Cout_6, Int_Cout_7;
    logic Int_Cout_8, Int_Cout_9, Int_Cout_10, Int_Cout_11, Int_Cout_12, Int_Cout_13, Int_Cout_14, Int_Cout_15, Int_Cout_16;


    adder_1_bit adder0(.a(a[0]), .b(b[0]), .cin(Cin), .out(Out[0]), .cout(Int_Cout_0));
    adder_1_bit adder1(.a(a[1]), .b(b[1]), .cin(Int_Cout_0), .out(Out[1]), .cout(Int_Cout_1));
    adder_1_bit adder2(.a(a[2]), .b(b[2]), .cin(Int_Cout_1), .out(Out[2]), .cout(Int_Cout_2));
    adder_1_bit adder3(.a(a[3]), .b(b[3]), .cin(Int_Cout_2), .out(Out[3]), .cout(Int_Cout_3));
    adder_1_bit adder4(.a(a[4]), .b(b[4]), .cin(Int_Cout_3), .out(Out[4]), .cout(Int_Cout_4));
    adder_1_bit adder5(.a(a[5]), .b(b[5]), .cin(Int_Cout_4), .out(Out[5]), .cout(Int_Cout_5));
    adder_1_bit adder6(.a(a[6]), .b(b[6]), .cin(Int_Cout_5), .out(Out[6]), .cout(Int_Cout_6));
    adder_1_bit adder7(.a(a[7]), .b(b[7]), .cin(Int_Cout_6), .out(Out[7]), .cout(Int_Cout_7));
    adder_1_bit adder8(.a(a[8]), .b(b[8]), .cin(Int_Cout_7), .out(Out[8]), .cout(Int_Cout_8));
    adder_1_bit adder9(.a(a[9]), .b(b[9]), .cin(Int_Cout_8), .out(Out[9]), .cout(Int_Cout_9));
    adder_1_bit adder10(.a(a[10]), .b(b[10]), .cin(Int_Cout_9), .out(Out[10]), .cout(Int_Cout_10));
    adder_1_bit adder11(.a(a[11]), .b(b[11]), .cin(Int_Cout_10), .out(Out[11]), .cout(Int_Cout_11));
    adder_1_bit adder12(.a(a[12]), .b(b[12]), .cin(Int_Cout_11), .out(Out[12]), .cout(Int_Cout_12));
    adder_1_bit adder13(.a(a[13]), .b(b[13]), .cin(Int_Cout_12), .out(Out[13]), .cout(Int_Cout_13));
    adder_1_bit adder14(.a(a[14]), .b(b[14]), .cin(Int_Cout_13), .out(Out[14]), .cout(Int_Cout_14));
  //  adder_1_bit adder15(.a(a[15]), .b(b[15]), .cin(Int_Cout_14), .out(Out[15]), .cout(Int_Cout_15));
    adder_1_bit adder15(.a(a[15]), .b(b[15]), .cin(Int_Cout_14), .out(Out[15]), .cout(Cout));
    
     
endmodule




//8bit Add
module adder_8bit(a, b, Cin, Out, Cout);
    
    input logic [7:0] a,b;
    input logic Cin;
    output logic [7:0] Out;
    output logic Cout;
    
    logic Int_Cout_0, Int_Cout_1, Int_Cout_2, Int_Cout_3, Int_Cout_4, Int_Cout_5, Int_Cout_6, Int_Cout_7, Int_Cout_8;


    adder_1_bit adder0(.a(a[0]), .b(b[0]), .cin(Cin), .out(Out[0]), .cout(Int_Cout_0));
    adder_1_bit adder1(.a(a[1]), .b(b[1]), .cin(Int_Cout_0), .out(Out[1]), .cout(Int_Cout_1));
    adder_1_bit adder2(.a(a[2]), .b(b[2]), .cin(Int_Cout_1), .out(Out[2]), .cout(Int_Cout_2));
    adder_1_bit adder3(.a(a[3]), .b(b[3]), .cin(Int_Cout_2), .out(Out[3]), .cout(Int_Cout_3));
    adder_1_bit adder4(.a(a[4]), .b(b[4]), .cin(Int_Cout_3), .out(Out[4]), .cout(Int_Cout_4));
    adder_1_bit adder5(.a(a[5]), .b(b[5]), .cin(Int_Cout_4), .out(Out[5]), .cout(Int_Cout_5));
    adder_1_bit adder6(.a(a[6]), .b(b[6]), .cin(Int_Cout_5), .out(Out[6]), .cout(Int_Cout_6));
    adder_1_bit adder7(.a(a[7]), .b(b[7]), .cin(Int_Cout_6), .out(Out[7]), .cout(Cout));
   // adder_1_bit adder8(.a(a[8]), .b(b[8]), .cin(Int_Cout_7), .out(Out[8]), .cout(Cout));
    
     
endmodule




//16 bit bitwise And
module AND_16bit(a,b,c);
    
    input logic [15:0] a,b;
    output logic [15:0] c;
    
    and and0(c[0], a[0], b[0]);
    and and1(c[1], a[1], b[1]);
    and and2(c[2], a[2], b[2]);
    and and3(c[3], a[3], b[3]);
    and and4(c[4], a[4], b[4]);
    and and5(c[5], a[5], b[5]);
    and and6(c[6], a[6], b[6]);
    and and7(c[7], a[7], b[7]);
    and and8(c[8], a[8], b[8]);
    and and9(c[9], a[9], b[9]);
    and and10(c[10], a[10], b[10]);
    and and11(c[11], a[11], b[11]);
    and and12(c[12], a[12], b[12]);
    and and13(c[13], a[13], b[13]);
    and and14(c[14], a[14], b[14]);
    and and15(c[15], a[15], b[15]);
//    and and16(c[16], a[16], b[16]);
        
endmodule




//16 bit or
module OR_16bit(c,a,b);

    input logic [15:0] a,b;
    output logic [15:0]c;
    
    genvar i;
    
    generate
        for (i =0; i<=15; i++)
            begin : OrGates
                or OrGate(c[i],a[i],b[i]);
            end 
    endgenerate;
    
endmodule




//16 bit not
module NOT_16bit(c,a);

    input logic [15:0] a;
    output logic [15:0] c;
    
    genvar i;
    
    generate 
        for(i=0; i<=15; i++)
            begin : NotGates
                not NotGate(c[i], a[i]);    
            end
    endgenerate;
    
endmodule




//8 bit not
module NOT_8bit(c,a);

    input logic [7:0] a;
    output logic [7:0] c;
    
    genvar i;
    
    generate 
        for(i=0; i<=7; i++)
            begin : NotGates
                not NotGate(c[i], a[i]);    
            end
    endgenerate;
endmodule



//and 4 primitive
module AND4(Z, A, B, C, D);

    input logic A,B,C,D;
    output logic Z;
    
    always_comb
        Z = A & B & C & D;
        
endmodule



//nor 2 primitive
module NOR2(Z, A, B );

    input logic A,B;
    output logic Z;
    
    always_comb
        Z = ~(A | B );      
endmodule




//nor 4 primitive
module NOR4(Z, A, B, C, D);

    input logic A,B,C,D;
    output logic Z;
    
    always_comb
        Z = ~(A | B | C | D);
        
endmodule




//16 bit 8 input mux
module Mux8_16bit(O, A, B, C, D, E, F, G, H, S);
    
    input logic [15:0] A,B,C,D,E,F,G,H;
    input logic [2:0] S;
    output logic [15:0] O;
    
    //wire
    logic [15:0] upper_mux_out, lower_mux_out;
    

    genvar i;
    
    generate
        for(i = 0; i<=15; i++)
            begin: dspMux
                mux_4 upper_mux(.I0(A[i]), .I1(B[i]), .I2(C[i]), .I3(D[i]), .S(S[1:0]), .O(lower_mux_out[i]));
                mux_4 lower_mux(.I0(E[i]), .I1(F[i]), .I2(G[i]), .I3(H[i]), .S(S[1:0]), .O(upper_mux_out[i]));
                
                mux_2 outer_mux(.I0(lower_mux_out[i]), .I1(upper_mux_out[i]), .S(S[2]) , .O(O[i]));            
            end   
    endgenerate
endmodule




//3 bit 2 input mux
module mux2_3bit(A,B,S,O);
  
  input logic [2:0] A,B;
  input logic S;
  output logic [2:0] O;
   
    genvar i;
    
    generate
        for(i = 0; i<=2; i++)
            begin: bit3_mux
                 mux_2 mux2_8bit(.I0(A[i]), .I1(B[i]), .S(S), .O(O[i]));
            end
    endgenerate
 endmodule




//8 bit 2 input mux
module mux2_8bit(A,B,S,O);
  
  input logic [7:0] A,B;
  input logic S;
  output logic [7:0] O;
   
    genvar i;
    
    generate
        for(i = 0; i<=7; i++)
            begin: bit8_mux
                 mux_2 mux2_8bit(.I0(A[i]), .I1(B[i]), .S(S), .O(O[i]));
                 
            end
    endgenerate

 endmodule
 
 
 //8 bit 2 input mux
module mux2_Parameterizedbit#(parameter WIDTH = 1)
(
  input logic [WIDTH-1:0] A,B,
  input logic S,
  output logic [WIDTH-1:0] O
);
  
    genvar i;
    
    generate
        for(i = 0; i<=WIDTH-1; i++)
            begin: bitparameteized_mux
                 mux_2 mux2_8bit(.I0(A[i]), .I1(B[i]), .S(S), .O(O[i]));
            end
    endgenerate

 endmodule



 
//8 bit 2 input mux
module mux2_9bit(A,B,S,O);
  
  input logic [8:0] A,B;
  input logic S;
  output logic [8:0] O;
   
    genvar i;
    
    generate
        for(i = 0; i<=8; i++)
            begin: bit9_mux
                 mux_2 mux2_8bit(.I0(A[i]), .I1(B[i]), .S(S), .O(O[i]));
                 
            end
    endgenerate

 endmodule 
 
 
 
 
//16 bit 2 input mux
module mux2_16bit(A,B,S,O);
  
  input logic [15:0] A,B;
  input logic S;
  output logic [15:0] O;
   
    genvar i;
    
    generate
        for(i = 0; i<=15; i++)
            begin: bit16_mux
                 mux_2 mux2_8bit(.I0(A[i]), .I1(B[i]), .S(S), .O(O[i]));
            end
    endgenerate

 endmodule
 
 
 
 
 //4:1 mux 
module mux4_16bit (I0,I1,I2,I3,S,O);
  input logic [15:0] I0,I1,I3,I2;
  input wire [1:0]S;
  output logic [15:0]O;
  
  genvar i;
  
   generate
        for(i = 0; i<=15; i++)
            begin: bit16_mux4
                 mux_4 mux4_16bit(.I0(I0[i]), .I1(I1[i]), .I2(I2[i]), .I3(I3[i]), .S(S), .O(O[i]));
            end
    endgenerate

 endmodule


 
 
 
 
 // 8 bit multiplier
 module multiplier_8bit (
    input  logic [7:0] A,
    input  logic [7:0] B,
 //   input  logic SignedMode,
    output logic [15:0] Out
);

    //always_comb begin
    //    if (SignedMode)
    //        Out = $signed(A) * $signed(B);
    //    else
         assign   Out = A * B;
    //end

endmodule




// SwitchBox to clb connector
module CBox_to_Clb_Connector (
                          E_output_logic, 
                          
                          Cin_8_to_16, Cin_16_to_24, Cin_24_to_32,
                          
                          bit0_a, bit0_b, bit0_c, bit0_d, bit0_e, bit0_f, bit0_Data_in, bit0_write_en_0, bit0_write_en_1, bit0_write_en_2, bit0_write_en_3, bit0_write_en_4, bit0_write_en_5, bit0_write_en_6, bit0_write_en_7, bit0_Cin_bits0, bit0_Cin_bits1,

                          bit1_a, bit1_b, bit1_c, bit1_d, bit1_e, bit1_f, bit1_Data_in, bit1_write_en_0, bit1_write_en_1, bit1_write_en_2, bit1_write_en_3, bit1_write_en_4, bit1_write_en_5, bit1_write_en_6, bit1_write_en_7, bit1_Cin_bits1,
                          
                          bit2_a, bit2_b, bit2_c, bit2_d, bit2_e, bit2_f, bit2_Data_in, bit2_write_en_0, bit2_write_en_1, bit2_write_en_2, bit2_write_en_3, bit2_write_en_4, bit2_write_en_5, bit2_write_en_6, bit2_write_en_7,bit2_Cin_bits1,
                          
                          bit3_a, bit3_b, bit3_c, bit3_d, bit3_e, bit3_f, bit3_Data_in, bit3_write_en_0, bit3_write_en_1, bit3_write_en_2, bit3_write_en_3, bit3_write_en_4, bit3_write_en_5, bit3_write_en_6, bit3_write_en_7, bit3_Cin_bits1,
                          
                          bit4_a, bit4_b, bit4_c, bit4_d, bit4_e, bit4_f, bit4_Data_in, bit4_write_en_0, bit4_write_en_1, bit4_write_en_2, bit4_write_en_3, bit4_write_en_4, bit4_write_en_5, bit4_write_en_6, bit4_write_en_7, bit4_Cin_bits1,
                          
                          bit5_a, bit5_b, bit5_c, bit5_d, bit5_e, bit5_f, bit5_Data_in, bit5_write_en_0, bit5_write_en_1, bit5_write_en_2, bit5_write_en_3, bit5_write_en_4, bit5_write_en_5, bit5_write_en_6, bit5_write_en_7, bit5_Cin_bits1, 
                          
                          bit6_a, bit6_b, bit6_c, bit6_d, bit6_e, bit6_f, bit6_Data_in, bit6_write_en_0, bit6_write_en_1, bit6_write_en_2, bit6_write_en_3, bit6_write_en_4, bit6_write_en_5, bit6_write_en_6, bit6_write_en_7, bit6_Cin_bits1,
                          
                          bit7_a, bit7_b, bit7_c, bit7_d, bit7_e, bit7_f, bit7_Data_in, bit7_write_en_0, bit7_write_en_1, bit7_write_en_2, bit7_write_en_3, bit7_write_en_4, bit7_write_en_5, bit7_write_en_6, bit7_write_en_7, bit7_Cin_bits1                         
                          );
    
    input logic  [132-1:0]    E_output_logic;
    
    
    output logic Cin_8_to_16, Cin_16_to_24, Cin_24_to_32;

    // bit 0
    output logic bit0_a, bit0_b, bit0_c, bit0_d, bit0_e, bit0_f, bit0_Data_in;
    output logic bit0_write_en_0, bit0_write_en_1, bit0_write_en_2, bit0_write_en_3, bit0_write_en_4, bit0_write_en_5, bit0_write_en_6, bit0_write_en_7;
    output logic bit0_Cin_bits0, bit0_Cin_bits1;

    // bit 1
    output logic bit1_a, bit1_b, bit1_c, bit1_d, bit1_e, bit1_f, bit1_Data_in;
    output logic bit1_write_en_0, bit1_write_en_1, bit1_write_en_2, bit1_write_en_3, bit1_write_en_4, bit1_write_en_5, bit1_write_en_6, bit1_write_en_7;
    output logic  bit1_Cin_bits1;

    // bit 2
    output logic bit2_a, bit2_b, bit2_c, bit2_d, bit2_e, bit2_f, bit2_Data_in;
    output logic bit2_write_en_0, bit2_write_en_1, bit2_write_en_2, bit2_write_en_3, bit2_write_en_4, bit2_write_en_5, bit2_write_en_6, bit2_write_en_7;
    output logic  bit2_Cin_bits1;

    // bit 3
    output logic bit3_a, bit3_b, bit3_c, bit3_d, bit3_e, bit3_f, bit3_Data_in;
    output logic bit3_write_en_0, bit3_write_en_1, bit3_write_en_2, bit3_write_en_3, bit3_write_en_4, bit3_write_en_5, bit3_write_en_6, bit3_write_en_7;
    output logic  bit3_Cin_bits1;

    // bit 4
    output logic bit4_a, bit4_b, bit4_c, bit4_d, bit4_e, bit4_f, bit4_Data_in;
    output logic bit4_write_en_0, bit4_write_en_1, bit4_write_en_2, bit4_write_en_3, bit4_write_en_4, bit4_write_en_5, bit4_write_en_6, bit4_write_en_7;
    output logic  bit4_Cin_bits1;

    // bit 5
    output logic bit5_a, bit5_b, bit5_c, bit5_d, bit5_e, bit5_f, bit5_Data_in;
    output logic bit5_write_en_0, bit5_write_en_1, bit5_write_en_2, bit5_write_en_3, bit5_write_en_4, bit5_write_en_5, bit5_write_en_6, bit5_write_en_7;
    output logic  bit5_Cin_bits1;

    // bit 6
    output logic bit6_a, bit6_b, bit6_c, bit6_d, bit6_e, bit6_f, bit6_Data_in;
    output logic bit6_write_en_0, bit6_write_en_1, bit6_write_en_2, bit6_write_en_3, bit6_write_en_4, bit6_write_en_5, bit6_write_en_6, bit6_write_en_7;
    output logic  bit6_Cin_bits1;

    // bit 7
    output logic bit7_a, bit7_b, bit7_c, bit7_d, bit7_e, bit7_f, bit7_Data_in;
    output logic bit7_write_en_0, bit7_write_en_1, bit7_write_en_2, bit7_write_en_3, bit7_write_en_4, bit7_write_en_5, bit7_write_en_6, bit7_write_en_7;
    output logic  bit7_Cin_bits1;
    
    

     always_comb
        begin      
           
            bit0_a = E_output_logic[0] ;
            bit0_b = E_output_logic[1] ;
            bit0_c = E_output_logic[2] ;
            bit0_d = E_output_logic[3] ;
            bit0_e = E_output_logic[4] ;
            bit0_f = E_output_logic[5] ;
            bit0_Data_in = E_output_logic[6] ;
            bit0_write_en_0 = E_output_logic[7] ;
            bit0_write_en_1 = E_output_logic[8] ;
            bit0_write_en_2 = E_output_logic[9] ;
            bit0_write_en_3 = E_output_logic[10] ;
            bit0_write_en_4 = E_output_logic[11] ;
            bit0_write_en_5 = E_output_logic[12] ;
            bit0_write_en_6 = E_output_logic[13] ;
            bit0_write_en_7 = E_output_logic[14] ;
            bit0_Cin_bits0 = E_output_logic[15] ;
            bit0_Cin_bits1 = E_output_logic[16] ;
            bit1_a = E_output_logic[17] ;
            bit1_b = E_output_logic[18] ;
            bit1_c = E_output_logic[19] ;
            bit1_d = E_output_logic[20] ;
            bit1_e = E_output_logic[21] ;
            bit1_f = E_output_logic[22] ;
            bit1_Data_in = E_output_logic[23] ;
            bit1_write_en_0 = E_output_logic[24] ;
            bit1_write_en_1 = E_output_logic[25] ;
            bit1_write_en_2 = E_output_logic[26] ;
            bit1_write_en_3 = E_output_logic[27] ;
            bit1_write_en_4 = E_output_logic[28] ;
            bit1_write_en_5 = E_output_logic[29] ;
            bit1_write_en_6 = E_output_logic[30] ;
            bit1_write_en_7 = E_output_logic[31] ;
            bit1_Cin_bits1 = E_output_logic[32] ;
            // bit 2
            bit2_a = E_output_logic[33] ;
            bit2_b = E_output_logic[34] ;
            bit2_c = E_output_logic[35] ;
            bit2_d = E_output_logic[36] ;
            bit2_e = E_output_logic[37] ;
            bit2_f = E_output_logic[38] ;
            bit2_Data_in = E_output_logic[39] ;
            bit2_write_en_0 = E_output_logic[40] ;
            bit2_write_en_1 = E_output_logic[41] ;
            bit2_write_en_2 = E_output_logic[42] ;
            bit2_write_en_3 = E_output_logic[43] ;
            bit2_write_en_4 = E_output_logic[44] ;
            bit2_write_en_5 = E_output_logic[45] ;
            bit2_write_en_6 = E_output_logic[46] ;
            bit2_write_en_7 = E_output_logic[47] ;
            bit2_Cin_bits1 = E_output_logic[48] ;
            // bit 3
            bit3_a = E_output_logic[49] ;
            bit3_b = E_output_logic[50] ;
            bit3_c = E_output_logic[51] ;
            bit3_d = E_output_logic[52] ;
            bit3_e = E_output_logic[53] ;
            bit3_f = E_output_logic[54] ;
            bit3_Data_in = E_output_logic[55] ;
            bit3_write_en_0 = E_output_logic[56] ;
            bit3_write_en_1 = E_output_logic[57] ;
            bit3_write_en_2 = E_output_logic[58] ;
            bit3_write_en_3 = E_output_logic[59] ;
            bit3_write_en_4 = E_output_logic[60] ;
            bit3_write_en_5 = E_output_logic[61] ;
            bit3_write_en_6 = E_output_logic[62] ;
            bit3_write_en_7 = E_output_logic[63] ;
            bit3_Cin_bits1 = E_output_logic[64] ;
            // bit 4
            bit4_a = E_output_logic[65] ;
            bit4_b = E_output_logic[66] ;
            bit4_c = E_output_logic[67] ;
            bit4_d = E_output_logic[68] ;
            bit4_e = E_output_logic[69] ;
            bit4_f = E_output_logic[70] ;
            bit4_Data_in = E_output_logic[71] ;
            bit4_write_en_0 = E_output_logic[72] ;
            bit4_write_en_1 = E_output_logic[73] ;
            bit4_write_en_2 = E_output_logic[74] ;
            bit4_write_en_3 = E_output_logic[75] ;
            bit4_write_en_4 = E_output_logic[76] ;
            bit4_write_en_5 = E_output_logic[77] ;
            bit4_write_en_6 = E_output_logic[78] ;
            bit4_write_en_7 = E_output_logic[79] ;
            bit4_Cin_bits1 = E_output_logic[80] ;
            // bit 5
            bit5_a = E_output_logic[81] ;
            bit5_b = E_output_logic[82] ;
            bit5_c = E_output_logic[83] ;
            bit5_d = E_output_logic[84] ;
            bit5_e = E_output_logic[85] ;
            bit5_f = E_output_logic[86] ;
            bit5_Data_in = E_output_logic[87] ;
            bit5_write_en_0 = E_output_logic[88] ;
            bit5_write_en_1 = E_output_logic[89] ;
            bit5_write_en_2 = E_output_logic[90] ;
            bit5_write_en_3 = E_output_logic[91] ;
            bit5_write_en_4 = E_output_logic[92] ;
            bit5_write_en_5 = E_output_logic[93] ;
            bit5_write_en_6 = E_output_logic[94] ;
            bit5_write_en_7 = E_output_logic[95] ;
            bit5_Cin_bits1 = E_output_logic[96] ;
            // bit 6
            bit6_a = E_output_logic[97] ;
            bit6_b = E_output_logic[98] ;
            bit6_c = E_output_logic[99] ;
            bit6_d = E_output_logic[100] ;
            bit6_e = E_output_logic[101] ;
            bit6_f = E_output_logic[102] ;
            bit6_Data_in = E_output_logic[103] ;
            bit6_write_en_0 = E_output_logic[104] ;
            bit6_write_en_1 = E_output_logic[105] ;
            bit6_write_en_2 = E_output_logic[106] ;
            bit6_write_en_3 = E_output_logic[107] ;
            bit6_write_en_4 = E_output_logic[108] ;
            bit6_write_en_5 = E_output_logic[109] ;
            bit6_write_en_6 = E_output_logic[110] ;
            bit6_write_en_7 = E_output_logic[111] ;
            bit6_Cin_bits1 = E_output_logic[112] ;
            // bit 7
            bit7_a = E_output_logic[113] ;
            bit7_b = E_output_logic[114] ;
            bit7_c = E_output_logic[115] ;
            bit7_d = E_output_logic[116] ;
            bit7_e = E_output_logic[117] ;
            bit7_f = E_output_logic[118] ;
            bit7_Data_in = E_output_logic[119] ;
            bit7_write_en_0 = E_output_logic[120] ;
            bit7_write_en_1 = E_output_logic[121] ;
            bit7_write_en_2 = E_output_logic[122] ;
            bit7_write_en_3 = E_output_logic[123] ;
            bit7_write_en_4 = E_output_logic[124] ;
            bit7_write_en_5 = E_output_logic[125] ;
            bit7_write_en_6 = E_output_logic[126] ;
            bit7_write_en_7 = E_output_logic[127] ;
            bit7_Cin_bits1 = E_output_logic[128] ;
            Cin_8_to_16 = E_output_logic[129] ;
            Cin_16_to_24 = E_output_logic[130] ;
            Cin_24_to_32 = E_output_logic[131] ;
            
        end
    
   
    
endmodule





// SwitchBox clb connector
module Clb_to_CBox_Connector (
                                  W_output_logic,
                                  
                                  bit0_out, bit0_Mem_out, bit0_O_6, bit0_O_5, bit0_Sum_0, bit0_Sum_1, bit0_Cout_lower, bit0_Sum_2, bit0_Sum_3, bit0_Cout_upper,
                                  
                                  bit1_O_6, bit1_O_5, bit1_Sum_0, bit1_Sum_1, bit1_Cout_lower, bit1_Sum_2, bit1_Sum_3, bit1_Cout_upper, bit1_out, bit1_Mem_out,
                                  
                                  bit2_O_6, bit2_O_5, bit2_Sum_0, bit2_Sum_1, bit2_Cout_lower, bit2_Sum_2, bit2_Sum_3, bit2_Cout_upper, bit2_out, bit2_Mem_out,
                                  
                                  bit3_O_6, bit3_O_5, bit3_Sum_0, bit3_Sum_1, bit3_Cout_lower, bit3_Sum_2, bit3_Sum_3, bit3_Cout_upper, bit3_out, bit3_Mem_out,
                                  
                                  bit4_O_6, bit4_O_5, bit4_Sum_0, bit4_Sum_1, bit4_Cout_lower, bit4_Sum_2, bit4_Sum_3, bit4_Cout_upper, bit4_out, bit4_Mem_out,
                                  
                                  bit5_O_6, bit5_O_5, bit5_Sum_0, bit5_Sum_1, bit5_Cout_lower, bit5_Sum_2, bit5_Sum_3, bit5_Cout_upper, bit5_out, bit5_Mem_out,
                                  
                                  bit6_O_6, bit6_O_5, bit6_Sum_0, bit6_Sum_1, bit6_Cout_lower, bit6_Sum_2, bit6_Sum_3, bit6_Cout_upper, bit6_out, bit6_Mem_out,
                                  
                                  bit7_O_6, bit7_O_5, bit7_Sum_0, bit7_Sum_1, bit7_Cout_lower, bit7_Sum_2, bit7_Sum_3, bit7_Cout_upper, bit7_out, bit7_Mem_out
                                 
                                  );
            
    output logic  [80-1:0]    W_output_logic;
    
    input logic bit0_out, bit0_Mem_out;
    input logic bit0_O_6, bit0_O_5;
    input logic bit0_Sum_0, bit0_Sum_1, bit0_Cout_lower, bit0_Sum_2, bit0_Sum_3, bit0_Cout_upper;

    input logic bit1_O_6, bit1_O_5;
    input logic bit1_Sum_0, bit1_Sum_1, bit1_Cout_lower, bit1_Sum_2, bit1_Sum_3, bit1_Cout_upper;
    input logic bit1_out, bit1_Mem_out;
    
    input logic bit2_O_6, bit2_O_5;
    input logic bit2_Sum_0, bit2_Sum_1, bit2_Cout_lower, bit2_Sum_2, bit2_Sum_3, bit2_Cout_upper;
    input logic bit2_out, bit2_Mem_out;
    
    
    input logic bit3_O_6, bit3_O_5;
    input logic bit3_Sum_0, bit3_Sum_1, bit3_Cout_lower, bit3_Sum_2, bit3_Sum_3, bit3_Cout_upper;
    input logic bit3_out, bit3_Mem_out;
    
    input logic bit4_O_6, bit4_O_5;
    input logic bit4_Sum_0, bit4_Sum_1, bit4_Cout_lower, bit4_Sum_2, bit4_Sum_3, bit4_Cout_upper;
    input logic bit4_out, bit4_Mem_out;

    input logic bit5_O_6, bit5_O_5;
    input logic bit5_Sum_0, bit5_Sum_1, bit5_Cout_lower, bit5_Sum_2, bit5_Sum_3, bit5_Cout_upper;
    input logic bit5_out, bit5_Mem_out;

    input logic bit6_O_6, bit6_O_5;
    input logic bit6_Sum_0, bit6_Sum_1, bit6_Cout_lower, bit6_Sum_2, bit6_Sum_3, bit6_Cout_upper;
    input logic bit6_out, bit6_Mem_out;
    
    input logic bit7_O_6, bit7_O_5;
    input logic bit7_Sum_0, bit7_Sum_1, bit7_Cout_lower, bit7_Sum_2, bit7_Sum_3, bit7_Cout_upper;
    input logic bit7_out, bit7_Mem_out;

    
    
    always_comb
        begin
            // bit 0
            W_output_logic[0] = bit0_out ;
            W_output_logic[1] = bit0_Mem_out ;
            W_output_logic[2] = bit0_O_6 ;
            W_output_logic[3] = bit0_O_5 ;
            W_output_logic[4] = bit0_Sum_0 ;
            W_output_logic[5] = bit0_Sum_1 ;
            W_output_logic[6] = bit0_Cout_lower ;
            W_output_logic[7] = bit0_Sum_2 ;
            W_output_logic[8] = bit0_Sum_3 ;
            W_output_logic[9] = bit0_Cout_upper ;
            
            // bit 1
            W_output_logic[10] = bit1_out ;
            W_output_logic[11] = bit1_Mem_out ;
            W_output_logic[12] = bit1_O_6 ;
            W_output_logic[13] = bit1_O_5 ;
            W_output_logic[14] = bit1_Sum_0 ;
            W_output_logic[15] = bit1_Sum_1 ;
            W_output_logic[16] = bit1_Cout_lower ;
            W_output_logic[17] = bit1_Sum_2 ;
            W_output_logic[18] = bit1_Sum_3 ;
            W_output_logic[19] = bit1_Cout_upper ;
            
            // bit 2
            W_output_logic[20] = bit2_out ;
            W_output_logic[21] = bit2_Mem_out ;
            W_output_logic[22] = bit2_O_6 ;
            W_output_logic[23] = bit2_O_5 ;
            W_output_logic[24] = bit2_Sum_0 ;
            W_output_logic[25] = bit2_Sum_1 ;
            W_output_logic[26] = bit2_Cout_lower ;
            W_output_logic[27] = bit2_Sum_2 ;
            W_output_logic[28] = bit2_Sum_3 ;
            W_output_logic[29] = bit2_Cout_upper ;
            
            // bit 3
            W_output_logic[30] = bit3_out ;
            W_output_logic[31] = bit3_Mem_out ;
            W_output_logic[32] = bit3_O_6 ;
            W_output_logic[33] = bit3_O_5 ;
            W_output_logic[34] = bit3_Sum_0 ;
            W_output_logic[35] = bit3_Sum_1 ;
            W_output_logic[36] = bit3_Cout_lower ;
            W_output_logic[37] = bit3_Sum_2 ;
            W_output_logic[38] = bit3_Sum_3 ;
            W_output_logic[39] = bit3_Cout_upper ;
            
            // bit 4
            W_output_logic[40] = bit4_out ;
            W_output_logic[41] = bit4_Mem_out ;
            W_output_logic[42] = bit4_O_6 ;
            W_output_logic[43] = bit4_O_5 ;
            W_output_logic[44] = bit4_Sum_0 ;
            W_output_logic[45] = bit4_Sum_1 ;
            W_output_logic[46] = bit4_Cout_lower ;
            W_output_logic[47] = bit4_Sum_2 ;
            W_output_logic[48] = bit4_Sum_3 ;
            W_output_logic[49] = bit4_Cout_upper ;
            
            // bit 5
            W_output_logic[50] = bit5_out ;
            W_output_logic[51] = bit5_Mem_out ;
            W_output_logic[52] = bit5_O_6 ;
            W_output_logic[53] = bit5_O_5 ;
            W_output_logic[54] = bit5_Sum_0 ;
            W_output_logic[55] = bit5_Sum_1 ;
            W_output_logic[56] = bit5_Cout_lower ;
            W_output_logic[57] = bit5_Sum_2 ;
            W_output_logic[58] = bit5_Sum_3 ;
            W_output_logic[59] = bit5_Cout_upper ;
            
            // bit 6
            W_output_logic[60] = bit6_out ;
            W_output_logic[61] = bit6_Mem_out ;
            W_output_logic[62] = bit6_O_6 ;
            W_output_logic[63] = bit6_O_5 ;
            W_output_logic[64] = bit6_Sum_0 ;
            W_output_logic[65] = bit6_Sum_1 ;
            W_output_logic[66] = bit6_Cout_lower ;
            W_output_logic[67] = bit6_Sum_2 ;
            W_output_logic[68] = bit6_Sum_3 ;
            W_output_logic[69] = bit6_Cout_upper ;
            
            // bit 7
            W_output_logic[70] = bit7_out ;
            W_output_logic[71] = bit7_Mem_out ;
            W_output_logic[72] = bit7_O_6 ;
            W_output_logic[73] = bit7_O_5 ;
            W_output_logic[74] = bit7_Sum_0 ;
            W_output_logic[75] = bit7_Sum_1 ;
            W_output_logic[76] = bit7_Cout_lower ;
            W_output_logic[77] = bit7_Sum_2 ;
            W_output_logic[78] = bit7_Sum_3 ;
            W_output_logic[79] = bit7_Cout_upper ;

        end


endmodule




// SwitchBox to dsp connector
//   67 routed DSP inputs, taken from the connection box lower lines (E_output_logic).
//   Not routed (stay out of this connector): clk, rst, cfg_flag, every cfg_* input, ALU_DSP_IN and ALU_DSP_Cin.
//   E_output_logic[7:0]=A  [15:8]=B  [23:16]=C  [31:24]=D  [39:32]=E  [47:40]=F  [63:48]=G  [66:64]=ALU_mode
module CBox_to_Dsp_Connector ( E_output_logic, A, B, C, D, E, F, G, ALU_mode );

    input  logic [67-1:0] E_output_logic;
    output logic [7:0]  A, B, C, D, E, F;
    output logic [15:0] G;
    output logic [2:0]  ALU_mode;

    always_comb
        begin
            A        = E_output_logic[7:0] ;
            B        = E_output_logic[15:8] ;
            C        = E_output_logic[23:16] ;
            D        = E_output_logic[31:24] ;
            E        = E_output_logic[39:32] ;
            F        = E_output_logic[47:40] ;
            G        = E_output_logic[63:48] ;
            ALU_mode = E_output_logic[66:64] ;
        end

endmodule




// dsp to SwitchBox connector
//   50 DSP outputs, put on the connection box upper lines (W_output_logic), in DSP port order:
//   W_output_logic[15:0]=ALU_DSP_Out  [16]=ALU_DSP_Cout  [32:17]=Out1  [48:33]=Out2  [49]=ZeroFlag
module Dsp_to_CBox_Connector ( W_output_logic, ALU_DSP_Out, ALU_DSP_Cout, Out1, Out2, ZeroFlag );

    output logic [50-1:0] W_output_logic;
    input  logic [15:0] ALU_DSP_Out, Out1, Out2;
    input  logic        ALU_DSP_Cout, ZeroFlag;

    always_comb
        begin
            W_output_logic[15:0]  = ALU_DSP_Out ;
            W_output_logic[16]    = ALU_DSP_Cout ;
            W_output_logic[32:17] = Out1 ;
            W_output_logic[48:33] = Out2 ;
            W_output_logic[49]    = ZeroFlag ;
        end

endmodule
