const std = @import("std");

pub fn solvePart1(init: std.process.Init, data: []const u8) !u64 {
    const gpa = init.gpa;
    var rows: std.ArrayList([]const u8) = .empty;
    defer rows.deinit(gpa);

    var it = std.mem.tokenizeScalar(u8, data, '\n');
    while (it.next()) |line| {
        const trimmed = std.mem.trimEnd(u8, line, "\r");
        if (trimmed.len == 0) continue;
        try rows.append(gpa, trimmed);
    }

    const h = rows.items.len;
    var count: u64 = 0;
    for (0..h) |r1| {
        const top = rows.items[r1];
        for (r1 + 1..h) |r2| {
            const bot = rows.items[r2];
            const k = r2 - r1;
            const w = @min(top.len, bot.len);
            if (k >= w) continue;
            for (0..w - k) |c| {
                if (top[c] == '#' and top[c + k] == '#' and bot[c] == '#' and bot[c + k] == '#') {
                    count += 1;
                }
            }
        }
    }
    return count;
}

pub fn solvePart2(init: std.process.Init, data: []const u8) !u64 {
    const gpa = init.gpa;
    var rows: std.ArrayList([]const u8) = .empty;
    defer rows.deinit(gpa);

    var it = std.mem.tokenizeAny(u8, data, "\r\n");
    while (it.next()) |line| try rows.append(gpa, line);

    const h: i64 = @intCast(rows.items.len);
    if (h == 0) return 0;

    const w: i64 = @intCast(rows.items[0].len);
    var count: u64 = 0;
    var y: i64 = 0;

    while (y < h) : (y += 1) {
        var x: i64 = 0;
        while (x < w) : (x += 1) {
            if (rows.items[@intCast(y)][@intCast(x)] != '#') continue;
            var a: i64 = 1;
            while (x + a < w and y + a < h) : (a += 1) {
                var b: i64 = 0;
                while (x - b >= 0 and y + a + b < h) : (b += 1) {
                    if (rows.items[@intCast(y + b)][@intCast(x + a)] != '#') continue;
                    if (rows.items[@intCast(y + a)][@intCast(x - b)] != '#') continue;
                    if (rows.items[@intCast(y + a + b)][@intCast(x + a - b)] != '#') continue;
                    count += 1;
                }
            }
        }
    }
    return count;
}
