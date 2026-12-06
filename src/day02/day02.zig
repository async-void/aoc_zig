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

pub fn solvePart2(data: []const u8) !u32 {
    var counts = std.mem.zeroes([6]u32);
    var remaining: u32 = 0;
    for (data) |ch| {
        const idx = colorIndex(ch) orelse continue;
        counts[idx] += 1;
        remaining += 1;
    }

    var pos: u8 = 0;
    var total: u32 = 0;
    while (remaining > 0) {
        var best_d: u8 = 0;
        var best_c: u8 = 0;
        var c: u8 = 0;
        while (c < 6) : (c += 1) {
            if (counts[c] == 0) continue;
            var d: u8 = (c + 6 - pos) % 6;
            if (d == 0) d = 6;
            if (d > best_d) {
                best_d = d;
                best_c = c;
            }
        }
        counts[best_c] -= 1;
        remaining -= 1;
        total += best_d;
        pos = best_c;
    }
    return total;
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
