const std = @import("std");
const utils = @import("utils");
const input = @import("input");
const day = @import("day05.zig");

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;
    const path = "src//day05//day05.txt";

    const data = if (try utils.fileExists(io, path))
        try utils.readFile(io, gpa, path)
    else
        try input.getInput(init, 2026, 5);
    defer gpa.free(data);

    const answer1 = try day.solvePart1(init, data);
    std.debug.print("Answer Part One: {d}\n", .{answer1});

    const answer2 = try day.solvePart2(init, data);
    std.debug.print("Answer Part Two: {d}\n", .{answer2});
}
