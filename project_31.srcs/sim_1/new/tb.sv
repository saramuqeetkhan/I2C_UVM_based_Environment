
////////////////////I2C MASTER

module i2c_master (
    input clk, rst,
    inout sda,
    input startbit, 
    input [7:0] op_addr,
    input [7:0] w_data,
    output reg [7:0] r_data,
    output reg scl
);

bit [7:0] mem[127:0];

bit op_bit;
int count =0;
int bitcount =0;
bit err;

reg sda_en;
reg sda_out;
wire sda_in;
assign sda_in = sda;

//when sda_en=1, sda_out will be directed to sda bus otherwise, bus will be released for sda_in.
assign sda= sda_en?sda_out:1'bz;

reg scl_clk=1;
reg scl_d;
wire scl_rising_edge;
wire scl_falling_edge;


//////////SCL Clk Gen

always @(posedge clk) begin
if(rst) begin
    scl_clk <= 1;
    count <=0;
    bitcount<=0;
end

else begin
    if(count<10) begin
        count<= count+1;
end

else begin
    scl_clk <= ~scl_clk;
    count <=0;
end
end
end

////// SCL Rising and Falling Edges Triggers.
//master & slave will both receive data/ack_bit on sda bus on falling edges of scl_clk and will send out data/ack_bit on rising edges of scl_clk.

always @(posedge clk) begin
    scl_d <= scl_clk;
end

    assign scl_rising_edge = (scl_clk==1) && (scl_d==0);
    assign scl_falling_edge = (scl_clk==0) && (scl_d==1);

///////////////////

typedef enum bit [3:0] {idle=0, start=1, send_address=2,get_ack=3, send_write_data=4, rec_read_data=5, get_ack1=6, send_ack=7, stop=8} state_type;
state_type state;

always @(posedge clk) begin
if (rst) begin
    scl <=1;
    count<=0;
    bitcount<=0;
    err <=0;
    state <= idle;
end

else begin

case(state)

    idle: begin
        scl <= 1;
        sda_en <= 1;
        sda_out<= 1;
        count<= 0;
        bitcount<=0;
        if(startbit) 
            state <= start;
        else
            state <= idle;
    end

    start: begin
        sda_en <= 1;
        sda_out<= 0;
        state <= send_address;
    end

    send_address: begin
        scl <= scl_clk;
        sda_en <= 1;
        
        if(scl_falling_edge) begin
           if(bitcount<=7) begin    
                sda_out <= op_addr[7-bitcount] ;
                bitcount <= bitcount+1;
                state <= send_address;
            end 
        else begin
            state <= get_ack;
            op_bit <= op_addr[0];
            bitcount <= 0;
            sda_en <= 0;
        end      
    end
            end 

    get_ack: begin
        scl <= scl_clk;

        if(scl_rising_edge) begin
            if(sda_in == 0) begin
                if(op_bit) 
                    state <= rec_read_data;
                else
                    state <= send_write_data;
            end
            else begin
                err++;
                state<= stop;     
        end
    end
    end

    send_write_data: begin
        scl <= scl_clk;
        sda_en <= 1;

    if(scl_falling_edge) begin
        if(bitcount<8) begin
                sda_out <= w_data[7-bitcount];
                bitcount <= bitcount+1;
                state <= send_write_data;
            end

        else begin
                bitcount <= 0;
                mem[op_addr[7:1]] <= w_data;
                state<= get_ack1;
            end
        end
    end

    rec_read_data: begin
        scl <= scl_clk;
        sda_en <= 0;

        if(bitcount<8) begin
            if(scl_rising_edge) begin
                r_data[7-bitcount] <= sda_in;
                bitcount <= bitcount+1;
                state <= rec_read_data;
            end
            end
            else begin
                bitcount <=0;
                state<= send_ack;
            end
        end


    get_ack1: begin
        scl <= scl_clk;
        sda_en <= 0;

        if(scl_rising_edge) begin
            if(sda_in == 0) begin
                state <= stop;
            end
            else begin
                err++;
                state<= stop;     
            end
        end
    end

    send_ack: begin
        scl <= scl_clk;      
        
        if(scl_falling_edge) begin
         sda_en <= 1;
                sda_out <= 0;
                state <= stop;
        end
    end

    stop: begin
     scl <= scl_clk;
            sda_en <= 1;
            sda_out<= 0;
            if(scl_rising_edge) begin
                scl <= 1;
                sda_out<= 1;
                state <= idle;   
            end
            end
default: state<= idle;

endcase
end
end
endmodule

////////////////////I2C SLAVE

module i2c_slave (
    input clk, rst,
    inout sda,
    input scl
);

bit [7:0] mem1[128];
bit [7:0] op_addr1;
bit [7:0] w_data1;
bit [7:0] r_data1;
bit op_bit1;

int count1 =0;
int bitcount1 =0;
bit err1;

reg scl_q;
wire scl_rising_edge1;
wire scl_falling_edge1;

reg sda_en1;
reg sda_out1;
wire sda_in1;
assign sda_in1 = sda;

assign sda= sda_en1?sda_out1:1'bz;

////// SCL Rising and Falling Edges Triggers

always @(posedge clk) begin

    scl_q <= scl;
end

    assign scl_rising_edge1 = (scl ==1) && (scl_q==0);
    assign scl_falling_edge1 = (scl ==0) && (scl_q==1);


typedef enum bit [3:0] {idle=0, start=1, get_address=2, send_ack=3, rec_write_data=4, send_read_data=5, send_ack1=6, get_ack=7, stop=8 } state_type1;
state_type1 state1;

always @(posedge clk) begin

if (rst) begin
    sda_en1 <= 0;
    count1<=0;
    bitcount1<=0;
    err1<=0;
end

else begin

case(state1)

    idle: begin
        sda_en1 <=0;       
        count1 <=0;
        bitcount1 <=0;
        if(scl && !sda_in1) 
            state1 <= get_address;
        else
            state1 <= idle;
    end

    get_address: begin
        
        sda_en1 <= 0;

        if(bitcount1 <= 7) begin
            if(scl_rising_edge1) begin
                op_addr1[7-bitcount1] <= sda_in1;
                bitcount1 <= bitcount1 + 1;
                state1 <= get_address;
            end 
        end 
        else begin
            state1 <= send_ack;
            op_bit1 <= op_addr1[0];
            bitcount1 <= 0;
        end      
    end

    send_ack:begin
    if(!op_bit1) begin
        if(scl_falling_edge1) begin
            if (sda_en1==0) begin
                sda_en1 <=1;
                sda_out1 <= 0;
            end
            else begin
                sda_en1<=0;
                state1 <= rec_write_data;         
            end
        end
    end

    else begin
            if(scl_falling_edge1) begin
                sda_en1 <=1;
                sda_out1 <= 0;
                r_data1 <= mem1[op_addr1[7:1]];
                state1 <= send_read_data;
            end
        end
    end

    rec_write_data: begin

        sda_en1 <=0;   
        if(bitcount1 < 8) begin
            if(scl_rising_edge1) begin
                w_data1[7-bitcount1] <= sda_in1;
                bitcount1 <= bitcount1 + 1;
                state1 <= rec_write_data;
            end
        end
        else begin
            bitcount1 <= 0;
            mem1[op_addr1[7:1]]= w_data1;
            state1 <= send_ack1;
        end
    end

    send_read_data: begin

        if(scl_falling_edge1) begin
            if(bitcount1<8) begin
                sda_en1 <=1;
                sda_out1 <= r_data1[7-bitcount1];                     
                bitcount1 <= bitcount1 + 1;
                state1 <= send_read_data;
            end
            else begin
                bitcount1 <=0;
                state1 <= get_ack;
            end
        end
    end  


   send_ack1: begin
        
        if(scl_falling_edge1) begin
            if(sda_en1==0) begin
                sda_en1 <= 1;
                sda_out1 <= 0;           
            end
            else begin
                sda_en1 <= 0;
                state1 <= stop;
            end
        end
    end


    get_ack: begin
        sda_en1 <=0;
            if(scl_rising_edge1) begin
                if(sda_in1 == 0)
                    state1 <= stop;
                else begin
                    err1++;
                    state1 <= stop;     
                end
            end
        end

    stop: begin
        sda_en1 <=0;
        state1 <= idle;
    end
default: state1 <= idle;
endcase
end
end
endmodule

////////////////I2C Module

module i2c (
    input clk, rst,
    inout sda,
    input startbit,
    input [7:0] address,
    input [7:0] write_data,
    output [7:0] read_data,
    output reg scl
);

pullup(sda);

i2c_master dut1(.clk(clk), .rst(rst), .sda(sda), .startbit(startbit), .op_addr(address), .w_data(write_data), .r_data(read_data), .scl(scl));
i2c_slave dut2(.clk(clk), .rst(rst), .sda(sda), .scl(scl));

endmodule

////////////////INTERFACE

interface i2c_inf;
    logic clk;
    logic rst;
    logic startbit;
    logic [7:0] address;
    logic [7:0] write_data;
    logic [7:0] read_data;
    wire sda;
    logic scl;
endinterface


///////////////VERIFICATION ENVIRONMENT
`include "uvm_macros.svh"
import uvm_pkg::*;

typedef enum bit [2:0] {reset_op=0, write_op=1, read_op=2} uvm_oper;

///////////////////Transaction

class transaction extends uvm_sequence_item;
`uvm_object_utils(transaction)

    rand uvm_oper oper_mode;
    logic rst;
    logic startbit;
    randc logic [6:0] address;
    logic [7:0] address_op;
    rand logic [7:0] write_data;
    logic [7:0] read_data;
    logic scl;
 
    constraint addr_c {address <=10;}

    function new(string name="transaction");
        super.new(name);
    endfunction

endclass

////////////////////SEQUENCES

class reset_seq extends uvm_sequence#(transaction);
    `uvm_object_utils(reset_seq)

    transaction t;

    function new(string name="reset_seq");
        super.new(name);
    endfunction

    virtual task body();
    t=transaction::type_id::create("t");
    
    repeat(1) begin

        start_item(t);
        assert(t.randomize());
        t.oper_mode= reset_op;
        t.write_data = 0;
        t.address = 0;
        `uvm_info("Seq", $sformatf("Oper_Mode: %s, data_write: %0d, address: %0d", t.oper_mode.name(),t.write_data, t.address), UVM_NONE)
        finish_item(t);
    end
    endtask
endclass
class write_seq extends uvm_sequence#(transaction);
    `uvm_object_utils(write_seq)

    transaction t;

    function new(string name="write_seq");
        super.new(name);
    endfunction

    virtual task body();
    
    t=transaction::type_id::create("t");
    repeat(11) begin


        start_item(t);
        assert(t.randomize());
        t.oper_mode= write_op;
        t.address_op = {t.address, 1'b0};
        `uvm_info("Seq", $sformatf("Oper_Mode: %s, data_write: %0d, address: %0d", t.oper_mode.name(),t.write_data, t.address), UVM_NONE)
        finish_item(t);
    end
    endtask
endclass

class read_seq extends uvm_sequence#(transaction);
    `uvm_object_utils(read_seq)

    transaction t;

    function new(string name="read_seq");
        super.new(name);
    endfunction

    virtual task body();
    t=transaction::type_id::create("t");   
       
    repeat(11) begin

        start_item(t);
        assert(t.randomize());
        t.oper_mode= read_op;
        t.address_op = {t.address, 1'b1};
        `uvm_info("Seq", $sformatf("Oper_Mode: %s, address: %0d", t.oper_mode.name(), t.address), UVM_NONE)
        finish_item(t);
    end
    endtask
endclass


/////////////////////DRIVER

class driver extends uvm_driver#(transaction);
    `uvm_component_utils(driver)
    transaction t;

    virtual i2c_inf vif;

    logic sda_q;

    function new(string name="driver", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual i2c_inf)::get(this, "", "vif", vif))
        `uvm_error("[DRV]", "Failed to access virtual interface");
    endfunction

    task reset_operation();
      @(posedge vif.clk);
        vif.rst <= 1;
        `uvm_info("[DRV]", "System reset: Start of simulation", UVM_NONE)
        @(posedge vif.clk);
            vif.rst <= 0;
            
    endtask

    task write_operation();
   
        @(posedge vif.clk);
           
            vif.rst<=0;
            vif.startbit <= 1;
            vif.address <= t.address_op;
            vif.write_data <= t.write_data;

         `uvm_info("[DRV]", $sformatf("Mode: %s, data_write: %0d, address: %0d", t.oper_mode.name(), t.write_data, t.address), UVM_NONE);
              @(posedge vif.clk);
              vif.startbit <= 0;
    endtask

    task read_operation();

        @(posedge vif.clk);
           
            vif.rst<=0;
            vif.startbit <= 1;;
            vif.address <= t.address_op;

        `uvm_info("[DRV]", $sformatf("Mode: %s, address: %0d", t.oper_mode.name(), t.address), UVM_NONE);
         @(posedge vif.clk);
         vif.startbit <= 0;
    endtask


    virtual task run_phase(uvm_phase phase);
   
    forever begin
    
        seq_item_port.get_next_item(t);

        case (t.oper_mode)
            reset_op: reset_operation();
            write_op: write_operation();
            read_op:  read_operation();
        endcase

        if(t.oper_mode!= reset_op) begin
        sda_q = vif.sda;

        do begin
            @(posedge vif.clk);
            sda_q <= vif.sda;
        end while (!((vif.scl == 1) && (sda_q == 0) && (vif.sda == 1)));
        end
        
        seq_item_port.item_done();

    end
    endtask
endclass

////////////////////////MONITOR

class monitor extends uvm_monitor;
    `uvm_component_utils(monitor)

    transaction t;
    virtual i2c_inf vif;
    logic sda_d;

    uvm_analysis_port #(transaction) send;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        t= transaction::type_id::create("t");
        send= new("send", this);
        if(!uvm_config_db#(virtual i2c_inf)::get(this,"", "vif", vif))
        `uvm_error("[MON]", "Failed to access virtual interface");
    endfunction

    virtual task run_phase(uvm_phase phase);

    forever begin
 
        @(posedge vif.clk);
        sda_d <= vif.sda;
        
        if(vif.rst) begin
            t.oper_mode = reset_op; 
            `uvm_info("MON", "SYSTEM RESET DETECTED", UVM_NONE);
            send.write(t);
        end

        else begin

        if((vif.scl==1) && (sda_d==0) && (vif.sda==1)) begin

                t.address_op = vif.address;
                t.write_data = vif.write_data;
                t.read_data = vif.read_data;
               if(t.address_op[0]==0)begin
               t.oper_mode = write_op;
               `uvm_info("[MON]", $sformatf("Mode: %s, data_write: %0d, address: %0d", t.oper_mode.name(), t.write_data, t.address_op[7:1]), UVM_NONE);
               end
               else begin
               t.oper_mode = read_op;
               `uvm_info("[MON]", $sformatf("Mode: %s, address: %0d, data_read:%d", t.oper_mode.name(), t.address_op[7:1], t.read_data), UVM_NONE);
                end
                
                send.write(t);  
            end
        end
        end
    endtask
endclass

///////////////////////SCOREBOARD

class scoreboard extends uvm_scoreboard;
    `uvm_component_utils(scoreboard)

    uvm_analysis_imp #(transaction, scoreboard) rec;

    bit [7:0] arr[128];
    bit [7:0] data_rd;
    bit [7:0] add;

    function new(string name="scoreboard", uvm_component parent);
        super.new(name, parent);
        foreach (arr[i]) begin
        arr[i] = 8'd0;
        end
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        rec= new("rec", this);
    endfunction

    virtual function void write(transaction t);
        if (t.oper_mode==reset_op) begin
        `uvm_info("[SCO]","System reset done", UVM_NONE);
        end
        
        else if (t.oper_mode==write_op) begin 
            arr[t.address_op[7:1]] = t.write_data; 
            `uvm_info("[SCO]", $sformatf("Mode: %s, Data_written: %d, stored at Address: %0d, arr[t.address]: %0d", t.oper_mode.name(), t.write_data, t.address_op[7:1], arr[t.address_op[7:1]]), UVM_NONE)
        end

        else if (t.oper_mode == read_op) begin
            data_rd= arr[t.address_op[7:1]];
            `uvm_info("[SCO]", $sformatf("Mode: %s, Data_read: %d, from Address: %0d, arr[t.address]: %0d", t.oper_mode.name(), t.read_data, t.address_op[7:1], arr[t.address_op[7:1]]), UVM_NONE)
            if(t.read_data==data_rd)
                `uvm_info("[SCO]", "Test Passed", UVM_NONE)
                else
                `uvm_info("[SCO]", "Test Failed", UVM_NONE)
        end
        $display("-----------------------------------------------");
    endfunction
endclass

//////////////////////AGENT

class agent extends uvm_agent;
    `uvm_component_utils(agent)

    uvm_sequencer#(transaction) seqr;
    driver drv;
    monitor mon;

    function new(string name="agent", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        seqr= uvm_sequencer#(transaction)::type_id::create("seqr", this);
        drv= driver::type_id::create("drv", this);
        mon= monitor::type_id::create("mon", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        drv.seq_item_port.connect(seqr.seq_item_export);
    endfunction
endclass


//////////////////////////ENVIRONMENT

class environment extends uvm_env;
    `uvm_component_utils(environment)

    agent agt;
    scoreboard sco;

    function new(string name="environment", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agt= agent::type_id::create("agt", this);
        sco= scoreboard::type_id::create("sco", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        agt.mon.send.connect(sco.rec);
    endfunction
endclass


/////////////////TEST

class test extends uvm_test;
    `uvm_component_utils(test);

    environment env;
    reset_seq rst_seq;
    write_seq wr_seq;
    read_seq rd_seq;

    function new(string name="test", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env= environment::type_id::create("env", this);
        rst_seq= reset_seq::type_id::create("rst_seq");
        wr_seq= write_seq::type_id::create("wr_seq");
        rd_seq= read_seq::type_id::create("rd_seq");
    endfunction

    virtual task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        rst_seq.start(env.agt.seqr);
        #50;
        wr_seq.start(env.agt.seqr);
        #50;
        rd_seq.start(env.agt.seqr);
        #1000;
        phase.drop_objection(this);
    endtask

endclass

////////////////////////Module TestBench

module tb;

    i2c_inf inf();
    i2c i2c_dut(.clk(inf.clk), .rst(inf.rst), .startbit(inf.startbit),
    .address(inf.address), .write_data(inf.write_data), .read_data(inf.read_data), .sda(inf.sda), .scl(inf.scl));

    initial begin
        inf.clk <=0;
    end


always #10 inf.clk = ~inf.clk;


initial begin
    uvm_config_db#(virtual i2c_inf)::set(null, "*", "vif", inf);
    run_test("test");
end

initial begin
    $dumpfile("dump.vcd");
    $dumpvars;
end

endmodule