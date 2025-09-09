import ctypes
import ctypes.wintypes

DWORD = ctypes.c_ulong
SIZE_T = ctypes.c_size_t
LPVOID = ctypes.c_void_p
LPCVOID = ctypes.c_void_p

kernel32 = ctypes.WinDLL('kernel32', use_last_error=True)

kernel32.OpenProcess.argtypes = [DWORD, ctypes.c_bool, DWORD]
kernel32.OpenProcess.restype = ctypes.c_void_p

kernel32.ReadProcessMemory.argtypes = [
    ctypes.c_void_p,    # hProcess
    LPCVOID,            # lpBaseAddress
    LPVOID,             # lpBuffer
    SIZE_T,             # nSize
    ctypes.POINTER(SIZE_T)  # lpNumberOfBytesRead
]
kernel32.ReadProcessMemory.restype = ctypes.c_bool

kernel32.CloseHandle.argtypes = [ctypes.c_void_p]
kernel32.CloseHandle.restype = ctypes.c_bool

def read_process_memory(pid, address, size):
    PROCESS_ALL_ACCESS = (0x000F0000 | 0x00100000 | 0xFFF)
    h_process = kernel32.OpenProcess(PROCESS_ALL_ACCESS, False, pid)
    if not h_process:
        print("Process failed to open!")
        return None
    
    try:
        buffer = ctypes.create_string_buffer(size)
        bytes_read = SIZE_T(0)
        
        success = kernel32.ReadProcessMemory(
            h_process,
            ctypes.c_void_p(address),
            buffer,
            size,
            ctypes.byref(bytes_read)
        )
        
        if not success:
            print("Memory read failed.")
            return None
        
        return buffer.raw[:bytes_read.value]
    finally:
        if h_process:
            kernel32.CloseHandle(h_process)

if __name__ == "__main__":
    try:
        #按照需求将这几个变量改成你目前的值
        target_pid = 58576
        target_address = 0x1d980ee0000
        read_size = 64
        
        memory_data = read_process_memory(target_pid, target_address, read_size)
        
        if memory_data:
            print("OK!")
            
    except Exception as e:
        print(f"error: {e}")
