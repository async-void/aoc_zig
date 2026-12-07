const std = @import("std");
const input = @import("input");
const day = @import("day03.zig");
const utils = @import("utils");

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;
    const path = "src\\day03\\day03.txt";

    const data = if (try utils.fileExists(io, path))
        try utils.readFile(io, gpa, path)
    else
        try input.getInput(init, 2026, 3);
    defer gpa.free(data);

    const answer = try day.solvePart1(init, data);
    std.debug.print("Answer Part One: {d}\n", .{answer});

    const answer2 = try day.solvePart2(init, data);
    std.debug.print("Answer Part Two: {d}\n", .{answer2});
}
