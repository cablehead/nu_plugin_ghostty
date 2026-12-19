// Windows: the program runs on a pseudoconsole (ConPTY, Windows 10 1809 and
// later), through kernel32 directly. main.zig calls this where POSIX calls
// forkpty, read, write, ioctl, waitpid and kill.
//
// The console host keeps the output pipe open after the program exits, so
// a read alone never sees the end. A thread per terminal waits for the
// program instead, lets the host finish drawing, and closes the
// pseudoconsole, which ends the reader's read. ClosePseudoConsole waits
// until the host has written everything, so the reader keeps reading while
// it runs.

const std = @import("std");

pub const HANDLE = *anyopaque;
const HPCON = *anyopaque;
const BOOL = c_int;
const DWORD = u32;
const COORD = extern struct { X: i16, Y: i16 };

const STARTUPINFOW = extern struct {
    cb: DWORD = 0,
    lpReserved: ?[*:0]u16 = null,
    lpDesktop: ?[*:0]u16 = null,
    lpTitle: ?[*:0]u16 = null,
    dwX: DWORD = 0,
    dwY: DWORD = 0,
    dwXSize: DWORD = 0,
    dwYSize: DWORD = 0,
    dwXCountChars: DWORD = 0,
    dwYCountChars: DWORD = 0,
    dwFillAttribute: DWORD = 0,
    dwFlags: DWORD = 0,
    wShowWindow: u16 = 0,
    cbReserved2: u16 = 0,
    lpReserved2: ?*u8 = null,
    hStdInput: ?HANDLE = null,
    hStdOutput: ?HANDLE = null,
    hStdError: ?HANDLE = null,
};
const STARTUPINFOEXW = extern struct { StartupInfo: STARTUPINFOW, lpAttributeList: ?*anyopaque };
const PROCESS_INFORMATION = extern struct { hProcess: ?HANDLE, hThread: ?HANDLE, dwProcessId: DWORD, dwThreadId: DWORD };

const EXTENDED_STARTUPINFO_PRESENT: DWORD = 0x00080000;
const STARTF_USESTDHANDLES: DWORD = 0x00000100;
const PROC_THREAD_ATTRIBUTE_PSEUDOCONSOLE: usize = 0x00020016;
const INFINITE: DWORD = 0xffffffff;
const WAIT_OBJECT_0: DWORD = 0;
const STD_INPUT_HANDLE: DWORD = @bitCast(@as(i32, -10));
const STD_OUTPUT_HANDLE: DWORD = @bitCast(@as(i32, -11));

extern "kernel32" fn CreatePipe(read: *?HANDLE, write: *?HANDLE, attrs: ?*anyopaque, size: DWORD) callconv(.winapi) BOOL;
extern "kernel32" fn CreatePseudoConsole(size: COORD, input: HANDLE, output: HANDLE, flags: DWORD, pc: *?HPCON) callconv(.winapi) i32;
extern "kernel32" fn ResizePseudoConsole(pc: HPCON, size: COORD) callconv(.winapi) i32;
extern "kernel32" fn ClosePseudoConsole(pc: HPCON) callconv(.winapi) void;
extern "kernel32" fn InitializeProcThreadAttributeList(list: ?*anyopaque, count: DWORD, flags: DWORD, size: *usize) callconv(.winapi) BOOL;
extern "kernel32" fn UpdateProcThreadAttribute(list: ?*anyopaque, flags: DWORD, attr: usize, value: ?*anyopaque, size: usize, prev: ?*anyopaque, ret: ?*usize) callconv(.winapi) BOOL;
extern "kernel32" fn DeleteProcThreadAttributeList(list: ?*anyopaque) callconv(.winapi) void;
extern "kernel32" fn CreateProcessW(app: ?[*:0]const u16, cmd: [*:0]u16, pattrs: ?*anyopaque, tattrs: ?*anyopaque, inherit: BOOL, flags: DWORD, env: ?*anyopaque, cwd: ?[*:0]const u16, si: *STARTUPINFOEXW, pi: *PROCESS_INFORMATION) callconv(.winapi) BOOL;
extern "kernel32" fn ReadFile(h: HANDLE, buf: [*]u8, len: DWORD, got: *DWORD, overlapped: ?*anyopaque) callconv(.winapi) BOOL;
extern "kernel32" fn WriteFile(h: HANDLE, buf: [*]const u8, len: DWORD, put: *DWORD, overlapped: ?*anyopaque) callconv(.winapi) BOOL;
extern "kernel32" fn CloseHandle(h: HANDLE) callconv(.winapi) BOOL;
extern "kernel32" fn WaitForSingleObject(h: HANDLE, ms: DWORD) callconv(.winapi) DWORD;
extern "kernel32" fn WaitForMultipleObjects(n: DWORD, hs: [*]const HANDLE, all: BOOL, ms: DWORD) callconv(.winapi) DWORD;
extern "kernel32" fn GetExitCodeProcess(h: HANDLE, code: *DWORD) callconv(.winapi) BOOL;
extern "kernel32" fn TerminateProcess(h: HANDLE, code: u32) callconv(.winapi) BOOL;
extern "kernel32" fn CreateEventW(attrs: ?*anyopaque, manual: BOOL, initial: BOOL, name: ?[*:0]const u16) callconv(.winapi) ?HANDLE;
extern "kernel32" fn SetEvent(h: HANDLE) callconv(.winapi) BOOL;
extern "kernel32" fn GetStdHandle(which: DWORD) callconv(.winapi) ?HANDLE;
extern "kernel32" fn SetEnvironmentVariableW(name: [*:0]const u16, value: ?[*:0]const u16) callconv(.winapi) BOOL;
extern "kernel32" fn QueryPerformanceCounter(count: *i64) callconv(.winapi) BOOL;
extern "kernel32" fn QueryPerformanceFrequency(freq: *i64) callconv(.winapi) BOOL;
extern "kernel32" fn Sleep(ms: DWORD) callconv(.winapi) void;

/// Room in each pipe for a repaint of a large window, so a resize or a close
/// does not stall on a full pipe while the reader waits for the terminal's lock.
const pipe_size: DWORD = 256 * 1024;
/// After the program exits, the pseudoconsole closes once its output has
/// been quiet this long, so the host's last frame is read first...
const quiet_ns: i64 = 100 * std.time.ns_per_ms;
/// ...or this long after the exit, whichever comes first.
const grace_ns: i64 = 1000 * std.time.ns_per_ms;

pub const Pty = struct {
    pc: HPCON,
    /// the program's output, which the reader reads
    out: HANDLE,
    /// the program's input, which main.zig keeps as the terminal's fd
    in: HANDLE,
    process: HANDLE,
    /// set by `hangup`, as SIGHUP is sent on POSIX
    hangup_event: HANDLE,
    waiter: std.Thread = undefined,
    code: i64 = 0,
    last_read: std.atomic.Value(i64) = .init(0),
};

pub fn stdin() HANDLE {
    return GetStdHandle(STD_INPUT_HANDLE).?;
}

pub fn stdout() HANDLE {
    return GetStdHandle(STD_OUTPUT_HANDLE).?;
}

pub fn nowNs() i64 {
    var freq: i64 = 1;
    var count: i64 = 0;
    _ = QueryPerformanceFrequency(&freq);
    _ = QueryPerformanceCounter(&count);
    return @intCast(@divTrunc(@as(i128, count) * std.time.ns_per_s, freq));
}

/// Bytes, or 0 at the end or on an error, as read() returns.
pub fn read(h: HANDLE, buf: []u8) usize {
    var got: DWORD = 0;
    if (ReadFile(h, buf.ptr, @intCast(buf.len), &got, null) == 0) return 0;
    return got;
}

/// Bytes, or 0 at the end, from the program's output.
pub fn readOutput(p: *Pty, buf: []u8) usize {
    const n = read(p.out, buf);
    p.last_read.store(nowNs(), .release);
    return n;
}

pub fn writeAll(h: HANDLE, bytes: []const u8) void {
    var off: usize = 0;
    while (off < bytes.len) {
        var put: DWORD = 0;
        const len: DWORD = @intCast(@min(bytes.len - off, 1 << 30));
        if (WriteFile(h, bytes.ptr + off, len, &put, null) == 0 or put == 0) return;
        off += put;
    }
}

/// One command line from argv, quoted as CommandLineToArgvW and the C
/// runtime read it back. Caller frees.
fn commandLine(alloc: std.mem.Allocator, argv: []const []const u8) ![:0]u16 {
    var line: std.ArrayList(u8) = .empty;
    defer line.deinit(alloc);
    for (argv, 0..) |arg, i| {
        if (i > 0) try line.append(alloc, ' ');
        if (arg.len > 0 and std.mem.indexOfAny(u8, arg, " \t\n\x0b\"") == null) {
            try line.appendSlice(alloc, arg);
            continue;
        }
        try line.append(alloc, '"');
        var slashes: usize = 0;
        for (arg) |ch| {
            if (ch == '\\') {
                slashes += 1;
                continue;
            }
            // Backslashes before a quote are doubled, and the quote escaped.
            const n = if (ch == '"') slashes * 2 + 1 else slashes;
            try line.appendNTimes(alloc, '\\', n);
            try line.append(alloc, ch);
            slashes = 0;
        }
        // Backslashes before the closing quote are doubled.
        try line.appendNTimes(alloc, '\\', slashes * 2);
        try line.append(alloc, '"');
    }
    return std.unicode.wtf8ToWtf16LeAllocZ(alloc, line.items) catch error.InvalidCommand;
}

/// Starts argv on a new pseudoconsole of cols by rows.
pub fn spawn(alloc: std.mem.Allocator, argv: []const []const u8, cols: u16, rows: u16) !*Pty {
    const cmd = try commandLine(alloc, argv);
    defer alloc.free(cmd);
    _ = SetEnvironmentVariableW(std.unicode.utf8ToUtf16LeStringLiteral("TERM"), std.unicode.utf8ToUtf16LeStringLiteral("xterm-256color"));

    // The host's ends of the two pipes are closed once it holds them, so the
    // output pipe ends when the host does.
    var in_r: ?HANDLE = null;
    var in_w: ?HANDLE = null;
    var out_r: ?HANDLE = null;
    var out_w: ?HANDLE = null;
    if (CreatePipe(&in_r, &in_w, null, pipe_size) == 0) return error.CreatePipeFailed;
    defer _ = CloseHandle(in_r.?);
    if (CreatePipe(&out_r, &out_w, null, pipe_size) == 0) return error.CreatePipeFailed;
    defer _ = CloseHandle(out_w.?);
    var pc: ?HPCON = null;
    if (CreatePseudoConsole(.{ .X = @intCast(cols), .Y = @intCast(rows) }, in_r.?, out_w.?, 0, &pc) != 0) return error.CreatePseudoConsoleFailed;
    errdefer ClosePseudoConsole(pc.?);

    var attrs_size: usize = 0;
    _ = InitializeProcThreadAttributeList(null, 1, 0, &attrs_size);
    const attrs = try alloc.alignedAlloc(u8, .of(usize), attrs_size);
    defer alloc.free(attrs);
    if (InitializeProcThreadAttributeList(attrs.ptr, 1, 0, &attrs_size) == 0) return error.AttributeListFailed;
    defer DeleteProcThreadAttributeList(attrs.ptr);
    if (UpdateProcThreadAttribute(attrs.ptr, 0, PROC_THREAD_ATTRIBUTE_PSEUDOCONSOLE, pc.?, @sizeOf(HPCON), null, null) == 0) return error.AttributeListFailed;

    // Standard handles named and null: otherwise Windows hands the program
    // the plugin's own stdin and stdout, the pipes to nushell, as they are
    // not console handles.
    var si: STARTUPINFOEXW = .{ .StartupInfo = .{ .cb = @sizeOf(STARTUPINFOEXW), .dwFlags = STARTF_USESTDHANDLES }, .lpAttributeList = attrs.ptr };
    var pi: PROCESS_INFORMATION = undefined;
    if (CreateProcessW(null, cmd.ptr, null, null, 0, EXTENDED_STARTUPINFO_PRESENT, null, null, &si, &pi) == 0) {
        _ = CloseHandle(in_w.?);
        _ = CloseHandle(out_r.?);
        return error.CreateProcessFailed;
    }
    _ = CloseHandle(pi.hThread.?);

    const p = try alloc.create(Pty);
    p.* = .{ .pc = pc.?, .out = out_r.?, .in = in_w.?, .process = pi.hProcess.?, .hangup_event = CreateEventW(null, 1, 0, null) orelse return error.CreateEventFailed };
    p.last_read.store(nowNs(), .release);
    p.waiter = try std.Thread.spawn(.{}, waitExit, .{p});
    return p;
}

/// Waits for the program to exit, or for `hangup`, then closes the
/// pseudoconsole and keeps the program's exit code.
fn waitExit(p: *Pty) void {
    const hs = [2]HANDLE{ p.process, p.hangup_event };
    if (WaitForMultipleObjects(2, &hs, 0, INFINITE) == WAIT_OBJECT_0) {
        const exited = nowNs();
        while (true) {
            const now = nowNs();
            if (now - p.last_read.load(.acquire) >= quiet_ns or now - exited >= grace_ns) break;
            Sleep(10);
        }
    }
    // Ends the reader's read once the host has written the rest. On a hangup
    // the host sends the program CTRL_CLOSE_EVENT; `kill` follows if needed.
    ClosePseudoConsole(p.pc);
    _ = WaitForSingleObject(p.process, INFINITE);
    var code: DWORD = 0;
    _ = GetExitCodeProcess(p.process, &code);
    p.code = code;
}

/// The program's exit code, once the reader has read to the end.
pub fn wait(p: *Pty) i64 {
    p.waiter.join();
    return p.code;
}

pub fn resize(p: *Pty, cols: u16, rows: u16) void {
    _ = ResizePseudoConsole(p.pc, .{ .X = @intCast(cols), .Y = @intCast(rows) });
}

/// As closing a terminal window does: the pseudoconsole closes.
pub fn hangup(p: *Pty) void {
    _ = SetEvent(p.hangup_event);
}

pub fn kill(p: *Pty) void {
    _ = TerminateProcess(p.process, 1);
}

/// Once `wait` has returned.
pub fn free(alloc: std.mem.Allocator, p: *Pty) void {
    _ = CloseHandle(p.in);
    _ = CloseHandle(p.out);
    _ = CloseHandle(p.process);
    _ = CloseHandle(p.hangup_event);
    alloc.destroy(p);
}
