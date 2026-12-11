const std = @import("std");
const Allocator = std.mem.Allocator;

const Params = struct {
    seed: []const u8,
    start: u64,
    plen: usize,
};

fn parse(input: []const u8) !Params {
    var toks = std.mem.tokenizeAny(u8, input, " \t\r\n");

    var seed: []const u8 = "";
    var start: u64 = 0;
    var plen: usize = 0;

    var idx: usize = 0;
    while (toks.next()) |tok| : (idx += 1) {
        switch (idx) {
            1 => seed = tok,
            4 => start = try std.fmt.parseInt(u64, tok, 10),
            7 => plen = try std.fmt.parseInt(usize, tok, 10),
            else => {},
        }
    }
    if (seed.len == 0 or start == 0 or plen == 0) return error.BadInput;
    return .{ .seed = seed, .start = start, .plen = plen };
}

fn extend(alloc: Allocator, seed: []const u8, needed: usize) ![]u8 {
    var s: std.ArrayList(u8) = .empty;
    errdefer s.deinit(alloc);

    try s.appendSlice(alloc, seed);

    var n: usize = 1;
    while (s.items.len < needed) : (n += 1) {
        const from = n - 1; // Nth letter, 0-indexed
        if (from + n > s.items.len) return error.StringTooShort;

        try s.ensureUnusedCapacity(alloc, n);

        var i: usize = 0;
        while (i < n) : (i += 1) {
            s.appendAssumeCapacity(s.items[from + n - 1 - i]);
        }
    }

    return s.toOwnedSlice(alloc);
}

pub fn solvePart1(alloc: Allocator, input: []const u8) ![]u8 {
    const p = try parse(input);
    const start: usize = @intCast(p.start);
    const needed = start - 1 + p.plen;

    const str = try extend(alloc, p.seed, needed);
    defer alloc.free(str);

    return alloc.dupe(u8, str[start - 1 .. start - 1 + p.plen]);
}

fn lenAfter(seed_len: u64, n: u64) u64 {
    return seed_len + n * (n + 1) / 2;
}

fn charAt(seed: []const u8, pos: u64) !u8 {
    const seed_len: u64 = seed.len;
    var p = pos;
    while (p > seed_len) {
        var lo: u64 = 1;
        var hi: u64 = 1 << 28;
        while (lo < hi) {
            const mid = lo + (hi - lo) / 2;
            if (lenAfter(seed_len, mid) >= p) {
                hi = mid;
            } else {
                lo = mid + 1;
            }
        }
        const n = lo;
        const before = lenAfter(seed_len, n - 1);
        const j = p - before; // 1..n
        const src = 2 * n - j; // 1-indexed source position
        if (src >= p) return error.StringTooShort;
        p = src;
    }
    return seed[p - 1];
}

pub fn solvePart2(alloc: Allocator, input: []const u8) ![]u8 {
    const p = try parse(input);
    const start = p.start + 100_000_000_000_000;

    const out = try alloc.alloc(u8, p.plen);
    errdefer alloc.free(out);

    for (out, 0..) |*c, i| {
        c.* = try charAt(p.seed, start + i);
    }
    return out;
}

test "part 1 example" {
    const alloc = std.testing.allocator;
    const result = try solvePart1(
        alloc,
        "Seed: abcde\nPassword start: 60\nPassword length: 8\n",
    );
    defer alloc.free(result);
    try std.testing.expectEqualStrings("dceacbed", result);
}

test "part 2 example" {
    const alloc = std.testing.allocator;
    const result = try solvePart2(
        alloc,
        "Seed: abcde\nPassword start: 60\nPassword length: 8\n",
    );
    defer alloc.free(result);
    try std.testing.expectEqualStrings("edebcaac", result);
}
