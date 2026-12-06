const std = @import("std");

pub fn getInput(init: std.process.Init, year: u16, day: u8) ![]u8 {
    const gpa = init.gpa;
    const io = init.io;

    const session_raw = try std.Io.Dir.cwd().readFileAlloc(init.io, "src\\.session", init.gpa, .limited(4096));
    defer gpa.free(session_raw);
    const session = std.mem.trim(u8, session_raw, " \t\r\n");

    var url_buf: [64]u8 = undefined;
    var path_buf: [64]u8 = undefined;
    const url = try std.fmt.bufPrint(&url_buf, "https://adventofcode.com/{d}/day/{d}/input", .{ year, day });

    var cookie_buf: [256]u8 = undefined;
    const cookie = try std.fmt.bufPrint(&cookie_buf, "session={s}", .{session});

    var client: std.http.Client = .{ .allocator = gpa, .io = io };
    defer client.deinit();

    var body: std.Io.Writer.Allocating = .init(gpa);
    defer body.deinit();

    const res = try client.fetch(.{
        .location = .{ .url = url },
        .method = .GET,
        .extra_headers = &.{
            .{ .name = "Cookie", .value = cookie },
        },
        .headers = .{ .user_agent = .{ .override = "github.com/async-void" } },
        .response_writer = &body.writer,
    });

    if (res.status != .ok) {
        std.debug.print("request failed: {d} {s}\n", .{ @intFromEnum(res.status), @tagName(res.status) });
        return error.BadStatus;
    }

    const input = body.written();
    const path = try std.fmt.bufPrint(&path_buf, "src/day{d:0>2}/day{d:0>2}.txt", .{ day, day },);
    try std.Io.Dir.cwd().writeFile(io, .{ .sub_path = path, .data = input });
    return try gpa.dupe(u8, body.written());
    
}