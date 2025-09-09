const std = @import("std");
const memory_access_denied = @import("memory_access_denied");

const windows=@cImport({
    @cInclude("windows.h");
    @cInclude("psapi.h");
});

const Atomic=std.atomic.Value(u8);

const ThreadState=struct{
    //退出标志：0=继续运行，1=退出
    should_exit: Atomic=Atomic.init(0),
    TrapAddress:?*anyopaque=null,
};

const PSAPI_WORKING_SET_EX_INFORMATION=extern struct{
    VirtualAddress:windows.PVOID=@import("std").mem.zeroes(windows.PVOID),
    VirtualAttributes:windows.LONG64=@import("std").mem.zeroes(windows.LONG64),
};

pub fn main() !void {
    const allocator=std.heap.page_allocator;//页分配器
    const state=try allocator.create(ThreadState);
    defer allocator.destroy(state);
    
    //申请一段内存
    state.TrapAddress=windows.VirtualAlloc(windows.NULL, 4096, windows.MEM_COMMIT | windows.MEM_RESERVE, windows.PAGE_READWRITE);
    defer _=windows.VirtualFree(state.TrapAddress, 0, windows.MEM_RELEASE);
    
    const thread=try std.Thread.spawn(.{},TrapThread,.{state});
    defer thread.join();//main 退出的时候先等待 TrapThread 退出
    
    std.debug.print("The process ID is {}.\n", .{windows.GetCurrentProcessId()});
    std.debug.print("Listening thread {*} has started, {*} is the trap address.\n", .{thread.getHandle(), state.TrapAddress});
    std.debug.print("Press the enter key to exit the program...\n", .{});
    
    var buffer:[256]u8=undefined;
    const in=std.fs.File.stdin();
    _= try in.read(&buffer);
    
    state.should_exit.store(1, .seq_cst);
}

fn TrapThread(state:*ThreadState)void{
    var PWINFO=PSAPI_WORKING_SET_EX_INFORMATION{};
    PWINFO.VirtualAddress=state.TrapAddress;
    
    if(windows.EmptyWorkingSet(windows.GetCurrentProcess())!=0){
        while(windows.QueryWorkingSetEx(windows.GetCurrentProcess(), &PWINFO, @sizeOf(PSAPI_WORKING_SET_EX_INFORMATION)) != 0){
            //检查退出标志
            if(state.should_exit.load(.seq_cst)==1){
                break;
            }
            
            if(PWINFO.VirtualAttributes&1 == 1){
                std.debug.print("Illegal access discovered!\n", .{});
                break;
            }
            
            std.Thread.sleep(std.time.ns_per_ms*100);
        }
    }
}