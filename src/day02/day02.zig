const std = @import("std");

pub fn solvePart1(data: []const u8) !u32 {
    var pos: u8 = 0;
    var total: u32 = 0;
    for (data) |ch| {
        const target = colorIndex(ch) orelse continue;
        var d: u8 = (target + 6 - pos) % 6;
        if (d == 0) d = 6;
        total += d;
        pos = target;
    }
    std.debug.print("total before return = {d}\n", .{total});
    return total;
}

pub fn solvePart2(input: []const u8) u64 {
    _ = input;
    @panic("Part 2 not implemented yet");
}

fn colorIndex(c: u8) ?u8 {
    return switch (c) {
        'r' => 0,
        'o' => 1,
        'y' => 2,
        'g' => 3,
        'b' => 4,
        'v' => 5,
        else => null,
    };
}
