const std = @import("std");
const utils = @import("utils");
const input = @import("input");
const day = @import("day08.zig");

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;
    const allocator = init.arena.allocator();
    const path = "src//day08//day08.txt";

    const data = if (try utils.fileExists(io, path))
        try utils.readFile(io, gpa, path)
    else
        try input.getInput(init, 2026, 8);
    defer gpa.free(data);

    const t1 = std.Io.Timestamp.now(io, .awake);
    const answer1 = try day.solvePart1(allocator, data);
    defer allocator.free(answer1);
    const e1 = t1.untilNow(io, .awake);

    const t2 = std.Io.Timestamp.now(io, .awake);
    const answer2 = try day.solvePart2(allocator, data);
    const e2 = t2.untilNow(io, .awake);

    std.debug.print("Part 1: {s} ({d} us)\n", .{ answer1, @divTrunc(e1.nanoseconds, 1000) });
    std.debug.print("Part 2: {s} ({d} us)\n", .{ answer2, @divTrunc(e2.nanoseconds, 1000) });
}
