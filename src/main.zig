const std = @import("std");
const input = @import("input.zig");
const day1 = @import("day01/day01.zig");

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;
    const path = "src\\day01\\day01.txt";

    const data = if (try fileExists(io, path))
        try readFile(io, gpa, path)
    else
        try input.getInput(init, 2026, 1);
    defer gpa.free(data);
    
    const answer = try day1.solvePart1(gpa, data);
    std.debug.print("Answer: {d}\n", .{answer});

    const answer2 = try day1.solvePart2(gpa, data);
    std.debug.print("Answer2: {d}\n", .{answer2});
}

fn readFile(io: std.Io, gpa: std.mem.Allocator, path: []const u8) ![]u8 {
    const file = try std.Io.Dir.cwd().openFile(io, path, .{});
    defer file.close(io);

    var buf: [4096]u8 = undefined;
    var reader = file.reader(io, &buf);
    return try reader.interface.allocRemaining(gpa, .limited(1024 * 1024));
}

fn fileExists(io: std.Io, path: []const u8) !bool {
    std.Io.Dir.cwd().access(io, path, .{}) catch |err| switch (err) {
        error.FileNotFound => return false,
        else => return err,
    };
    return true;
}
